import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/foundation.dart';
import 'package:text_prep/text_prep.dart';

import '../../data/repositories/project_audio_repository.dart';
import '../../data/repositories/project_repository.dart';
import '../../domain/exam_settings.dart';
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
    this.part = LessonPart.body,
    required this.number,
    required this.turn,
    required this.text,
    required this.cause,
  });

  /// [LessonPart.body] hoặc câu dẫn nào.
  final LessonPart part;

  /// Thứ tự trong nội dung bài, hoặc trong câu dẫn, từ 1.
  final int number;

  /// Thứ tự của lượt thoại hoặc đoạn chứa câu, từ 1. Câu dẫn thì luôn là 1.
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
    this.part = LessonPart.body,
    this.characterId,
    this.remaining,
    this.regenerated,
  });

  final RenderStage stage;

  /// Số câu đã xong. Bài phát nhiều lần thì mỗi câu vẫn chỉ tính một lần.
  final int done;
  final int total;

  /// Chữ như trong transcript và người nói của câu đang xử lý.
  final String? text;
  final LessonPart part;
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
/// nguyên. Mỗi câu chỉ lấy một lần dù bài phát mấy lần: các lần sau chép lại mẫu
/// đã ghi. Bài chỉ đổi khoảng nghỉ hoặc cấu trúc bài thi thì nội dung được chép
/// từ bản đang có, không gọi model và không cần cache. Mỗi lúc chỉ tạo một bài, xem `RenderQueue`.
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
    final lines = _linesOf(script);
    final (sentences, tagProblems) = await control._run(
      _prepare(
        [for (final line in lines) line.text],
        [for (final line in lines) line.voice?.accent ?? Accent.us],
        script.settings.tags,
        script.dictionary,
      ),
    );
    if (tagProblems > 0) throw RenderTagException(tagProblems);
    if (!sentences.any(
      (s) => lines[s.line].part == LessonPart.body && s.read.parts.isNotEmpty,
    )) {
      throw const RenderNothingToReadException();
    }
    final job = _Job(script, control, onProgress, lines, sentences);
    final source = await _findSource(job);
    if (source != null) {
      try {
        return await _create(job, source);
      } on ProjectAudioLostException {
        // Bản cũ hỏng: tạo như chưa từng có.
      }
    }
    await _create(job, null);
  }

  /// Mỗi dòng phải đọc đúng một lần, theo thứ tự nghe lần đầu.
  static List<_Line> _linesOf(RenderScript script) {
    final settings = script.settings;
    _Line? announcement(LessonPart part) => switch (settings.exam.texts[part]) {
      null || '' => null,
      final text => (
        part: part,
        turn: 1,
        segmentId: null,
        characterId: null,
        text: text,
        voice: findTtsVoice(settings.exam.voiceId ?? ''),
        speed: settings.speed,
      ),
    };
    return [
      ?announcement(LessonPart.intro),
      ?announcement(LessonPart.question),
      for (final (i, line) in script.lines.indexed)
        (
          part: LessonPart.body,
          turn: i + 1,
          segmentId: line.segmentId,
          characterId: line.characterId,
          text: line.text,
          voice: findTtsVoice(line.voiceId ?? ''),
          speed: line.speed,
        ),
      ?announcement(LessonPart.again),
    ];
  }

  /// Những câu lấy được từ bản đang có. Null khi nội dung bài phải đọc lại.
  Future<_Source?> _findSource(_Job job) async {
    final script = job.script;
    final audio = await _audios.findForMix(script);
    if (audio == null) return null;
    final timeline = await _store.readTimeline(audio.directory);
    if (timeline == null) return null;
    final found = <int, TimelineSentence>{};

    /// Bản cũ có thể đã phát nhiều lần: chỉ lấy lần đầu của mỗi phần. False khi
    /// chữ không khớp, vì bản app mới tách câu khác đi.
    bool take(LessonPart part) {
      final wanted = [
        for (final (i, s) in job.sentences.indexed)
          if (job.lines[s.line].part == part && !s.read.isPause) i,
      ];
      final old = [...timeline.sentences.where((s) => s.part == part)];
      final first = [
        for (final sentence in old)
          if (sentence.play == old.first.play) sentence,
      ];
      if (!listEquals(
        [for (final s in first) (s.segmentId, s.text)],
        [
          for (final i in wanted)
            (job.lineOf(i).segmentId, job.sentences[i].read.display),
        ],
      )) {
        return false;
      }
      for (final (i, sentence) in first.indexed) {
        found[wanted[i]] = sentence;
      }
      return true;
    }

    if (!take(LessonPart.body)) return null;
    final reread = script.settings.announcementsIn(
      DictionaryDifference(audio.dictionary, script.dictionary),
    );
    for (final part in announcedParts) {
      if (script.settings.announcesLike(audio.settings, part, reread)) {
        take(part);
      }
    }
    return (
      path: _store.wavPath(audio.directory),
      timeline: timeline,
      sentences: found,
    );
  }

  Future<void> _create(_Job job, _Source? source) async {
    final lengths = _lengths(job, [
      for (final i in job.sentences.indexed.map((s) => s.$1))
        if (source?.sentences[i] == null) i,
    ]);
    // Cache có thể phải dọn trong lúc tạo: giữ mọi câu của bài, kể cả câu có sẵn
    // mà tới cuối bài mới ghép.
    final release = lengths.isEmpty
        ? () {}
        : await _sentences.hold(lengths.keys);
    try {
      await _write(job, source, lengths);
    } finally {
      release();
    }
  }

  Future<void> _write(
    _Job job,
    _Source? source,
    Map<String, int> lengths,
  ) async {
    final _Job(:script, :control, :onProgress, :sentences) = job;
    final isCopy =
        source != null &&
        sentences.indexed.every(
          (s) => s.$2.read.parts.isEmpty || source.sentences.containsKey(s.$1),
        );
    if (!isCopy) {
      final known = await control._run(_sentences.known(lengths.keys));
      lengths.removeWhere((key, _) => known.contains(key));
    }
    // Đếm câu, không đếm từng chữ cái của câu đánh vần.
    final unread = {
      for (var i = 0; i < sentences.length; i++)
        if (_keys(job, i) case final keys when keys.any(lengths.containsKey))
          keys.join(),
    }.length;
    final estimate = _Estimate(lengths);
    final hasAudio = await _audios.find(script.projectId) != null;
    final regenerated = hasAudio && unread > 0 ? unread : null;
    var synthesized = 0;
    final total = sentences.where((s) => !s.read.isPause).length;
    void saving() => onProgress(
      RenderProgress(
        stage: RenderStage.saving,
        done: total,
        total: total,
        remaining: Duration.zero,
        regenerated: regenerated,
      ),
    );
    if (isCopy) saving();
    await _store.deleteUnused(await _audios.directories());

    final exam = script.settings.exam;
    final draft = await _store.create(script.projectId);
    var isFinished = false;
    try {
      final timeline = TimelineBuilder(
        sampleRate: PcmAudio.sampleRate,
        pauses: script.settings.pauses,
      );
      // Chỗ đã ghi của từng câu trong tệp mới, để các lần phát sau chép lại.
      final written = <int, (int start, int end, List<String> unknownWords)>{};
      final copies = <AudioPiece>[];
      Future<void> flush() async {
        if (control.isCancelled) throw const RenderCancelledException();
        if (copies.isEmpty) return;
        await draft.copy([...copies]);
        copies.clear();
      }

      Future<void> append(int silence, Float32List samples) async {
        await flush();
        await draft.append(silence, samples);
      }

      Future<void> beepOnce() async {
        final samples = beep(PcmAudio.sampleRate);
        await append(timeline.addBeep(samples.length), samples);
      }

      var done = 0;
      Future<void> say(LessonPart part, int play) async {
        for (var i = 0; i < sentences.length; i++) {
          final line = job.lineOf(i);
          if (line.part != part) continue;
          final read = sentences[i].read;
          if (read.isPause) {
            timeline.rest(samplesOf(read.pauseAfter));
            continue;
          }
          int add(int sampleCount, [List<String> unknownWords = const []]) =>
              timeline.add(
                part: part,
                play: play,
                segmentId: line.segmentId,
                characterId: line.characterId,
                text: read.display,
                sampleCount: sampleCount,
                unknownWords: unknownWords,
              );
          // Câu chỉ có dấu câu vẫn nằm trong timeline để transcript đủ chữ.
          if (read.parts.isEmpty) {
            add(0);
            if (written[i] == null) done++;
            written[i] = (0, 0, const []);
            timeline.rest(samplesOf(read.pauseAfter));
            continue;
          }
          timeline.rest(samplesOf(read.parts.first.before));
          if (written[i] case (final start, final end, final words)) {
            final silence = add(end - start, words);
            copies.add((path: null, silence: silence, start: start, end: end));
          } else if (source?.sentences[i] case final old?) {
            final length = old.endSample - old.startSample;
            final silence = add(length, old.unknownWords);
            copies.add((
              path: source!.path,
              silence: silence,
              start: old.startSample,
              end: old.endSample,
            ));
            written[i] = (
              timeline.length - length,
              timeline.length,
              old.unknownWords,
            );
            done++;
          } else {
            onProgress(
              RenderProgress(
                stage: RenderStage.reading,
                done: done,
                total: total,
                text: read.display,
                part: part,
                characterId: line.characterId,
                remaining: estimate.remaining,
                regenerated: regenerated,
              ),
            );
            if (control._paused case final paused?) {
              await control._run(paused.future);
            }
            if (control.isCancelled ||
                !await _audios.exists(script.projectId)) {
              throw const RenderCancelledException();
            }
            final watch = Stopwatch()..start();
            final audio = await control._run(
              _read(job, i, onSynthesized: () => synthesized++),
            );
            estimate.finish(_keys(job, i), watch.elapsed);
            final length = audio.samples.length;
            await append(add(length, audio.unknownWords), audio.samples);
            written[i] = (
              timeline.length - length,
              timeline.length,
              audio.unknownWords,
            );
            done++;
          }
          timeline.rest(samplesOf(read.pauseAfter));
        }
      }

      if (exam.hasBeep) await beepOnce();
      await say(LessonPart.intro, 1);
      await say(LessonPart.question, 1);
      timeline.addQuestionTime(samplesOf(Duration(seconds: exam.questionTime)));
      for (var play = 1; play <= exam.playCount; play++) {
        if (play > 1) await say(LessonPart.again, play);
        await say(LessonPart.body, play);
      }
      if (exam.hasBeep) await beepOnce();
      if (!isCopy) saving();
      final built = timeline.build();
      await append(built.trailingSilence, Float32List(0));
      final directory = await draft.finish(built);
      isFinished = true;
      await _save(
        script,
        control,
        directory,
        built,
        movePosition: source == null
            ? null
            : (position) => source.timeline.movePosition(position, built),
      );
      // Chỉ có số lượng: nội dung bài không được vào log.
      debugPrint('render: $total sentences, $synthesized synthesized');
    } finally {
      if (!isFinished) await draft.discard();
    }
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

  /// Đọc câu thứ [index]; lỗi thì thử lại đúng một lần. Xoá gói giọng làm engine
  /// bỏ câu đang chờ, khi đó lần thử lại báo không có giọng.
  Future<PcmAudio> _read(
    _Job job,
    int index, {
    required void Function() onSynthesized,
  }) async {
    final line = job.lineOf(index);
    final read = job.sentences[index].read;
    final voice = line.voice;
    if (voice == null) throw const RenderNoVoiceException();
    for (var isRetry = false; ; isRetry = true) {
      try {
        return await _sentences.load(
          read,
          voice: voice,
          speed: line.speed,
          jobId: job.control.jobId,
          onSynthesized: onSynthesized,
        );
      } on TtsVoiceUnavailableException {
        throw const RenderNoVoiceException();
      } on TtsException catch (error) {
        if (job.control.isCancelled) throw const RenderCancelledException();
        if (!isRetry) continue;
        throw RenderSentenceException(
          part: line.part,
          number: job.numberOf(index),
          turn: line.turn,
          text: read.display,
          cause: error,
        );
      }
    }
  }

  /// Khoá cache của các câu [indexes] → số ký tự của bản đọc.
  Map<String, int> _lengths(_Job job, List<int> indexes) => {
    for (final index in indexes)
      for (final (i, key) in _keys(job, index).indexed)
        key: job.sentences[index].read.parts[i].text.length,
  };

  /// Khoá cache của từng phần trong câu, rỗng khi chưa có giọng.
  List<String> _keys(_Job job, int index) {
    final line = job.lineOf(index);
    return switch (line.voice) {
      null => const [],
      final voice => _sentences.keysOf(
        job.sentences[index].read,
        voice: voice,
        speed: line.speed,
      ),
    };
  }
}

/// Một lần tạo bài, sau khi đã tách câu.
class _Job {
  _Job(this.script, this.control, this.onProgress, this.lines, this.sentences);

  final RenderScript script;
  final RenderControl control;
  final void Function(RenderProgress progress) onProgress;
  final List<_Line> lines;

  /// Mọi câu phải có tiếng, mỗi câu một lần, đúng thứ tự nghe lần đầu.
  final List<_Sentence> sentences;

  _Line lineOf(int index) => lines[sentences[index].line];

  /// Thứ tự của câu trong phần chứa nó, từ 1.
  int numberOf(int index) => sentences
      .take(index + 1)
      .where((s) => !s.read.isPause && lines[s.line].part == lineOf(index).part)
      .length;
}

/// Một lượt thoại, một đoạn hoặc một câu dẫn.
typedef _Line = ({
  LessonPart part,
  int turn,
  int? segmentId,
  int? characterId,
  String text,
  TtsVoice? voice,
  int speed,
});

/// Bản đang có và chỗ của các câu còn dùng được, theo vị trí trong
/// `_Job.sentences`.
typedef _Source = ({
  String path,
  Timeline timeline,
  Map<int, TimelineSentence> sentences,
});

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

/// [line] là vị trí trong `_Job.lines`.
typedef _Sentence = ({int line, ScriptSentence read});

/// Tách tag, tách câu và chuẩn hoá cả bài ngoài main isolate: bài dài mất vài
/// trăm mili giây. Kèm số tag sai cú pháp của cả bài.
Future<(List<_Sentence>, int)> _prepare(
  List<String> lines,
  List<Accent> accents,
  TagOptions options,
  ReadingDictionary dictionary,
) => Isolate.run(
  () => (
    [
      for (final (i, line) in lines.indexed)
        for (final sentence in splitSentences(line))
          (
            line: i,
            read: readSentence(
              sentence,
              options: options,
              accent: accents[i],
              dictionary: dictionary,
            ),
          ),
    ],
    lines.fold(0, (sum, line) => sum + countTagProblems(line)),
  ),
);
