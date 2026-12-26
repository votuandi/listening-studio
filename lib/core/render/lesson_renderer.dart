import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/foundation.dart';
import 'package:text_prep/text_prep.dart';

import '../../data/repositories/project_audio_repository.dart';
import '../../domain/render_script.dart';
import '../audio/sentence_audio.dart';
import '../tts/tts_backend.dart';
import '../tts/tts_voices.dart';
import 'project_audio_store.dart';

/// Lý do không tạo được bài. `toString` không chứa nội dung bài, để ghi log
/// được.
sealed class RenderException implements Exception {
  const RenderException();

  @override
  String toString() => '$runtimeType';
}

/// Một câu đã thử lại mà vẫn không đọc được.
class RenderSentenceException extends RenderException {
  const RenderSentenceException({
    required this.number,
    required this.turn,
    required this.text,
    required this.cause,
  });

  /// Thứ tự trong cả bài, từ 1.
  final int number;

  /// Thứ tự của lượt thoại hoặc đoạn chứa câu, từ 1.
  final int turn;

  /// Chữ của câu như trong transcript, chỉ để hiện cho giáo viên.
  final String text;
  final TtsException cause;
}

/// Bài không có chữ nào để đọc.
class RenderNothingToReadException extends RenderException {
  const RenderNothingToReadException();
}

/// Bài có tag sai cú pháp.
class RenderTagException extends RenderException {
  const RenderTagException(this.count);

  final int count;
}

/// Gói giọng chưa cài, hoặc bị xoá trong lúc tạo.
class RenderNoVoiceException extends RenderException {
  const RenderNoVoiceException();
}

class RenderNotEnoughSpaceException extends RenderException {
  const RenderNotEnoughSpaceException();
}

/// Không ghi được tệp hoặc DB.
class RenderNotSavedException extends RenderException {
  const RenderNotSavedException();
}

/// Bị huỷ, hoặc bài đã bị xoá.
class RenderCancelledException extends RenderException {
  const RenderCancelledException();
}

enum RenderStage { preparing, reading, saving }

/// Tiến độ tạo một bài.
class RenderProgress {
  const RenderProgress({
    this.stage = RenderStage.preparing,
    this.done = 0,
    this.total = 0,
    this.text,
    this.characterId,
    this.remaining,
    this.regenerated,
  });

  final RenderStage stage;

  /// Số câu đã xong.
  final int done;
  final int total;

  /// Chữ như trong transcript và người nói của câu đang xử lý.
  final String? text;
  final int? characterId;

  /// Null khi chưa đủ số liệu để ước tính.
  final Duration? remaining;

  /// Số câu model phải đọc khi tạo lại bài đã có âm thanh, phần còn lại lấy từ
  /// cache. Null khi tạo lần đầu, hoặc khi không phải đọc câu nào.
  final int? regenerated;

  /// Thứ tự của câu đang xử lý, từ 1.
  int get current => done < total ? done + 1 : total;
  int get percent => total == 0 ? 0 : done * 100 ~/ total;
}

/// Điều khiển một lần tạo bài từ bên ngoài.
class RenderControl {
  /// [jobId] phải mới cho mỗi lần tạo, xem `TtsEngine.cancel`.
  RenderControl(this.jobId);

  final String jobId;
  final _cancelled = Completer<void>();
  Completer<void>? _paused;

  bool get isCancelled => _cancelled.isCompleted;
  bool get isPaused => _paused != null;

  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }

  /// Dừng trước câu kế tiếp cho đến khi [resume].
  void pause() => _paused ??= Completer();

  void resume() {
    _paused?.complete();
    _paused = null;
  }

  /// Chờ [work], hoặc bỏ dở ngay khi bị huỷ.
  Future<T> _run<T>(Future<T> work) async {
    if (!isCancelled) {
      await Future.any<void>([work.then((_) {}), _cancelled.future]);
    }
    if (isCancelled) {
      work.ignore();
      throw const RenderCancelledException();
    }
    return work;
  }
}

/// Tạo bài nghe: chuẩn hoá, đọc từng câu (hoặc lấy từ cache), ghi nối tiếp ra
/// WAV kèm timeline, rồi thay bản cũ. Hỏng hay bị huỷ ở đâu thì bản cũ vẫn còn
/// nguyên. Bài chỉ đổi khoảng nghỉ thì ghép lại từ bản đang có, không gọi model
/// và không cần cache. Mỗi lúc chỉ tạo một bài, xem `RenderQueue`.
class LessonRenderer {
  LessonRenderer({
    required this._sentences,
    required this._audios,
    required this._store,
  });

  final SentenceAudio _sentences;
  final ProjectAudioRepository _audios;
  final ProjectAudioStore _store;

  /// Lỗi luôn là [RenderException].
  Future<void> render(
    RenderScript script, {
    required RenderControl control,
    required void Function(RenderProgress progress) onProgress,
  }) async {
    try {
      await _render(script, control, onProgress);
    } on RenderException {
      rethrow;
    } on FileSystemException catch (error) {
      throw error.osError?.errorCode == _noSpace
          ? const RenderNotEnoughSpaceException()
          : const RenderNotSavedException();
    } on Exception {
      throw const RenderNotSavedException();
    }
  }

  /// ENOSPC, cùng giá trị trên Android và iOS.
  static const _noSpace = 28;

  Future<void> _render(
    RenderScript script,
    RenderControl control,
    void Function(RenderProgress progress) onProgress,
  ) async {
    onProgress(const RenderProgress());
    final voices = [
      for (final line in script.lines) findTtsVoice(line.voiceId ?? ''),
    ];
    final (sentences, tagProblems) = await control._run(
      _prepare(script.lines, [
        for (final voice in voices) voice?.accent ?? Accent.us,
      ], script.settings.tags),
    );
    if (tagProblems > 0) throw RenderTagException(tagProblems);
    if (!sentences.any((sentence) => sentence.read.parts.isNotEmpty)) {
      throw const RenderNothingToReadException();
    }
    final shown = [
      for (final sentence in sentences)
        if (!sentence.read.isPause) sentence,
    ];
    if (await _mix(script, control, onProgress, shown)) return;
    final lengths = _lengths(script.lines, sentences, voices);
    // Cache có thể phải dọn trong lúc tạo: giữ mọi câu của bài, kể cả câu có sẵn
    // mà tới cuối bài mới ghép.
    final release = await _sentences.hold(lengths.keys);
    try {
      await _create(script, control, onProgress, sentences, voices, lengths);
    } finally {
      release();
    }
  }

  Future<void> _create(
    RenderScript script,
    RenderControl control,
    void Function(RenderProgress progress) onProgress,
    List<_Sentence> sentences,
    List<TtsVoice?> voices,
    Map<String, int> lengths,
  ) async {
    final known = await control._run(_sentences.known(lengths.keys));
    lengths.removeWhere((key, _) => known.contains(key));
    // Đếm câu, không đếm từng chữ cái của câu đánh vần.
    final unread = {
      for (final sentence in sentences)
        if (_keys(sentence, script.lines, voices) case final keys
            when keys.any(lengths.containsKey))
          keys.join(),
    }.length;
    final estimate = _Estimate(lengths);
    final hasAudio = await _audios.find(script.projectId) != null;
    final regenerated = hasAudio && unread > 0 ? unread : null;
    var synthesized = 0;
    await _store.deleteUnused(await _audios.directories());

    final draft = await _store.create(script.projectId);
    var isFinished = false;
    try {
      final timeline = TimelineBuilder(
        sampleRate: PcmAudio.sampleRate,
        pauses: script.settings.pauses,
      );
      final total = sentences.where((s) => !s.read.isPause).length;
      var done = 0;
      // Tổng `[pause N]` chưa ghi vào timeline.
      var pause = Duration.zero;
      for (final sentence in sentences) {
        final read = sentence.read;
        if (read.isPause) {
          pause += read.pauseAfter;
          continue;
        }
        final line = script.lines[sentence.line];
        if (read.parts.isNotEmpty) pause += read.parts.first.before;
        onProgress(
          RenderProgress(
            stage: RenderStage.reading,
            done: done,
            total: total,
            text: read.display,
            characterId: line.characterId,
            remaining: estimate.remaining,
            regenerated: regenerated,
          ),
        );
        if (control._paused case final paused?) {
          await control._run(paused.future);
        }
        if (control.isCancelled || !await _audios.exists(script.projectId)) {
          throw const RenderCancelledException();
        }
        done++;
        // Câu chỉ có dấu câu vẫn nằm trong timeline để transcript đủ chữ.
        if (read.parts.isEmpty) {
          timeline.add(
            segmentId: line.segmentId,
            characterId: line.characterId,
            text: read.display,
            sampleCount: 0,
            tagPause: samplesOf(pause),
          );
          pause = read.pauseAfter;
          continue;
        }
        final voice = voices[sentence.line];
        if (voice == null) throw const RenderNoVoiceException();
        final watch = Stopwatch()..start();
        final audio = await control._run(
          _read(
            sentence,
            done,
            voice,
            line.speed,
            control,
            onSynthesized: () => synthesized++,
          ),
        );
        estimate.finish(_keys(sentence, script.lines, voices), watch.elapsed);
        final silence = timeline.add(
          segmentId: line.segmentId,
          characterId: line.characterId,
          text: read.display,
          sampleCount: audio.samples.length,
          unknownWords: audio.unknownWords,
          tagPause: samplesOf(pause),
        );
        pause = read.pauseAfter;
        await draft.append(silence, audio.samples);
      }
      onProgress(
        RenderProgress(
          stage: RenderStage.saving,
          done: total,
          total: total,
          remaining: Duration.zero,
          regenerated: regenerated,
        ),
      );
      final built = timeline.build(tagPause: samplesOf(pause));
      await draft.append(built.trailingSilence, Float32List(0));
      final directory = await draft.finish(built);
      isFinished = true;
      await _save(script, control, directory, built);
      // Chỉ có số lượng: nội dung bài không được vào log.
      debugPrint('render: $total sentences, $synthesized synthesized');
    } finally {
      if (!isFinished) await draft.discard();
    }
  }

  /// Ghép lại từ bản đang có khi chỉ khoảng nghỉ đã đổi. Trả về false khi phải
  /// tạo như thường.
  Future<bool> _mix(
    RenderScript script,
    RenderControl control,
    void Function(RenderProgress progress) onProgress,
    List<_Sentence> sentences,
  ) async {
    final audio = await _audios.findForMix(script);
    if (audio == null) return false;
    final old = await _store.readTimeline(audio.directory);
    // Tệp mất, hoặc bản app mới tách câu khác đi.
    if (old == null ||
        !listEquals(
          [for (final s in old.sentences) (s.segmentId, s.text)],
          [
            for (final s in sentences)
              (script.lines[s.line].segmentId, s.read.display),
          ],
        )) {
      return false;
    }
    onProgress(
      RenderProgress(
        stage: RenderStage.saving,
        done: sentences.length,
        total: sentences.length,
        remaining: Duration.zero,
      ),
    );
    final mixed = old.withPauses(script.settings.pauses);
    await _store.deleteUnused(await _audios.directories());
    final draft = await _store.create(script.projectId);
    var isFinished = false;
    try {
      try {
        await draft.copyFrom(_store.wavPath(audio.directory), old, mixed);
      } on ProjectAudioLostException {
        return false;
      }
      final directory = await draft.finish(mixed);
      isFinished = true;
      await _save(
        script,
        control,
        directory,
        mixed,
        movePosition: (position) => old.movePosition(position, mixed),
      );
    } finally {
      if (!isFinished) await draft.discard();
    }
    debugPrint('render: ${sentences.length} sentences, 0 synthesized');
    return true;
  }

  /// Cho bài dùng bản vừa ghi xong ở [directory] rồi xoá bản cũ.
  Future<void> _save(
    RenderScript script,
    RenderControl control,
    String directory,
    Timeline timeline, {
    Duration Function(Duration position)? movePosition,
  }) async {
    final old = await _audios.find(script.projectId);
    var isSaved = false;
    try {
      isSaved =
          !control.isCancelled &&
          await _audios.save(
            script,
            directory: directory,
            duration: timeline.duration,
            movePosition: movePosition,
          );
    } finally {
      if (!isSaved) await _store.delete(directory);
    }
    if (!isSaved) throw const RenderCancelledException();
    if (old != null) await _store.delete(old.directory);
  }

  /// Đọc một câu; lỗi thì thử lại đúng một lần. Xoá gói giọng làm engine bỏ câu
  /// đang chờ, khi đó lần thử lại báo không có giọng.
  Future<PcmAudio> _read(
    _Sentence sentence,
    int number,
    TtsVoice voice,
    int speed,
    RenderControl control, {
    required void Function() onSynthesized,
  }) async {
    for (var isRetry = false; ; isRetry = true) {
      try {
        return await _sentences.load(
          sentence.read,
          voice: voice,
          speed: speed,
          jobId: control.jobId,
          onSynthesized: onSynthesized,
        );
      } on TtsVoiceUnavailableException {
        throw const RenderNoVoiceException();
      } on TtsException catch (error) {
        if (control.isCancelled) throw const RenderCancelledException();
        if (!isRetry) continue;
        throw RenderSentenceException(
          number: number,
          turn: sentence.line + 1,
          text: sentence.read.display,
          cause: error,
        );
      }
    }
  }

  /// Khoá cache của mọi câu đọc được → số ký tự của bản đọc.
  Map<String, int> _lengths(
    List<RenderLine> lines,
    List<_Sentence> sentences,
    List<TtsVoice?> voices,
  ) {
    final lengths = <String, int>{};
    for (final sentence in sentences) {
      for (final (i, key) in _keys(sentence, lines, voices).indexed) {
        lengths[key] = sentence.read.parts[i].text.length;
      }
    }
    return lengths;
  }

  /// Khoá cache của từng phần trong câu, rỗng khi chưa có giọng.
  List<String> _keys(
    _Sentence sentence,
    List<RenderLine> lines,
    List<TtsVoice?> voices,
  ) => switch (voices[sentence.line]) {
    null => const [],
    final voice => _sentences.keysOf(
      sentence.read,
      voice: voice,
      speed: lines[sentence.line].speed,
    ),
  };
}

/// Thời gian còn lại, chỉ tính những câu model phải đọc. Nhờ vậy đầu bài lấy từ
/// cache rất nhanh cũng không làm số này sai.
class _Estimate {
  _Estimate(this._unread);

  /// Khoá cache của phần chưa đọc → số ký tự của bản đọc.
  final Map<String, int> _unread;
  Duration _elapsed = Duration.zero;
  int _read = 0;

  Duration? get remaining {
    final left = _unread.values.fold(0, (sum, length) => sum + length);
    if (left == 0) return Duration.zero;
    return _read == 0 ? null : _elapsed * (left / _read);
  }

  void finish(List<String> keys, Duration elapsed) {
    var length = 0;
    for (final key in keys) {
      length += _unread.remove(key) ?? 0;
    }
    if (length == 0) return;
    _read += length;
    _elapsed += elapsed;
  }
}

/// [line] là vị trí trong `RenderScript.lines`.
typedef _Sentence = ({int line, ScriptSentence read});

/// Tách tag, tách câu và chuẩn hoá cả bài ngoài main isolate: bài dài mất vài
/// trăm mili giây. Kèm số tag sai cú pháp của cả bài.
Future<(List<_Sentence>, int)> _prepare(
  List<RenderLine> lines,
  List<Accent> accents,
  TagOptions options,
) => Isolate.run(
  () => (
    [
      for (final (i, line) in lines.indexed)
        for (final sentence in splitSentences(line.text))
          (
            line: i,
            read: readSentence(sentence, options: options, accent: accents[i]),
          ),
    ],
    lines.fold(0, (sum, line) => sum + countTagProblems(line.text)),
  ),
);
