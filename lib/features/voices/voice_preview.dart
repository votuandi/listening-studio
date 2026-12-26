import 'dart:async';
import 'dart:isolate';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:text_prep/text_prep.dart';

import '../../core/audio/pcm_player.dart';
import '../../core/audio/sentence_audio.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/tts/spoken_sample.dart';
import '../../core/tts/tts_backend.dart';
import '../../core/tts/tts_engine.dart';
import '../../core/tts/tts_providers.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/reading_time.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/tts_error_message.dart';

/// Thứ đang nghe thử: [target] là id của giọng, hoặc lượt thoại, câu của bài.
/// [isPlaying] là `false` trong lúc chờ model tạo câu; [unknownWords] có khi câu
/// bắt đầu phát có thêm từ lạ.
typedef VoicePreviewState = ({
  Object target,
  bool isPlaying,
  List<String> unknownWords,
});

/// Một lượt thoại hoặc một câu của bài để nghe thử. Khác chữ, giọng, tốc độ
/// hay cách đọc tag là một bản khác, nên nút của bản mới không nhận tình trạng
/// của bản cũ.
typedef PreviewText = ({
  int id,
  String text,
  String? voiceId,
  int speed,
  TagOptions tags,
});

/// Cách đọc của một mục trong từ điển phát âm để nghe thử.
typedef ReadingPreview = ({String word, String reading});

/// Tạo hoặc lấy âm thanh của một câu cho tác vụ `jobId`.
typedef _LoadClip = Future<PcmAudio> Function(String jobId);

/// Nghe thử giọng và câu của bài, mỗi lúc chỉ một thứ. `null` khi im lặng.
class VoicePreview extends Notifier<VoicePreviewState?> {
  /// Tăng mỗi lần bấm, để kết quả của lần cũ đến muộn bị bỏ. Dùng chung cho cả
  /// app vì engine nhớ mã tác vụ đã huỷ.
  static int _lastTurn = 0;

  late TtsEngine _engine;
  late PcmPlayer _player;
  late SentenceAudio _sentences;
  int? _turn;

  @override
  VoicePreviewState? build() {
    _engine = ref.watch(ttsEngineProvider);
    _sentences = ref.watch(sentenceAudioProvider);
    // Giữ trình phát sống từ lúc bấm nghe đến khi model đọc xong.
    _player = ref.watch(pcmPlayerProvider);
    final lifecycle = AppLifecycleListener(onHide: stop);
    // Giọng đang đọc không còn trong danh sách, có khi gói của nó sắp bị xoá.
    ref.listen(activeVoicePackProvider, (_, _) => stop());
    ref.onDispose(() {
      lifecycle.dispose();
      _cancel();
    });
    return null;
  }

  /// Đọc [text] bằng [voiceId] ở tốc độ [speed] phần trăm, hoặc dừng nếu chính
  /// giọng đó đang đọc. Giọng khác đang đọc thì dừng ngay. Ném [TtsException]
  /// khi không tạo được câu, [Exception] khác khi không phát được.
  Future<void> toggle(
    String voiceId,
    String text, {
    int speed = normalSpeed,
    TagOptions tags = const TagOptions(),
  }) => _toggle(voiceId, () async {
    final sentence = spokenSample(
      text,
      options: tags,
      accent: findTtsVoice(voiceId)?.accent ?? Accent.us,
      dictionary: await _dictionary(),
    );
    return [
      (jobId) async => readParts(
        sentence,
        (spoken) => _engine.synthesize(
          spoken,
          voiceId: voiceId,
          speed: speed / normalSpeed,
          jobId: jobId,
          priority: TtsPriority.preview,
        ),
      ),
    ];
  });

  /// Nghe [target] đúng như khi từ đó nằm trong bài.
  Future<void> toggleReading(ReadingPreview target, TtsVoice voice) =>
      _toggle(target, () {
        // Từ gốc có thể còn trống lúc đang nhập.
        const word = 'Word';
        final sentence = readSentence(
          word,
          accent: voice.accent,
          dictionary: ReadingDictionary([
            (word: word, reading: target.reading, matchCase: false),
          ]),
        );
        return [
          (jobId) => _sentences.load(
            sentence,
            voice: voice,
            speed: normalSpeed,
            jobId: jobId,
            priority: TtsPriority.preview,
          ),
        ];
      });

  /// Từ điển phát âm đang lưu.
  Future<ReadingDictionary> _dictionary() async => ReadingDictionary(
    await ref.read(pronunciationRepositoryProvider).getAll(),
  );

  /// Như [toggle], nhưng đọc trọn [target] của bài, từng câu một, dùng chung
  /// cache với lúc tạo cả bài. `[pause N]` ở đầu và cuối đoạn chữ thì bỏ qua:
  /// không ai muốn chờ im lặng khi nghe thử. Chữ có tag sai thì ném
  /// [TtsTagException], không đọc cú pháp.
  Future<void> toggleText(PreviewText target, TtsVoice voice) {
    var keys = const <String>[];
    return _toggle(target, hold: () => _sentences.hold(keys), () async {
      final sentences = await _prepare(
        target,
        voice.accent,
        await _dictionary(),
      );
      if (sentences.isEmpty) throw const TtsNothingToReadException();
      keys = [
        for (final (_, sentence) in sentences)
          ..._sentences.keysOf(sentence, voice: voice, speed: target.speed),
      ];
      return [
        for (final (pause, sentence) in sentences)
          (jobId) => _sentences.load(
            sentence,
            voice: voice,
            speed: target.speed,
            jobId: jobId,
            priority: TtsPriority.preview,
            before: pause,
          ),
      ];
    });
  }

  /// [hold] giữ các câu trong cache cho tới khi nghe xong hoặc bị dừng.
  Future<void> _toggle(
    Object target,
    FutureOr<List<_LoadClip>> Function() prepare, {
    Future<void Function()> Function()? hold,
  }) async {
    final stopping = state?.target == target;
    final stopped = stop();
    if (stopping) return stopped;

    final turn = _turn = ++_lastTurn;
    final heard = <String>{};
    state = (target: target, isPlaying: false, unknownWords: const []);
    void Function()? release;
    try {
      await stopped;
      if (!_isCurrent(turn)) return;
      final clips = await prepare();
      if (!_isCurrent(turn)) return;
      release = await hold?.call();
      if (!_isCurrent(turn)) return;
      var next = clips.first(_job(turn));
      for (var i = 0; i < clips.length; i++) {
        final audio = await next;
        if (!_isCurrent(turn)) return;
        final known = heard.length;
        heard.addAll(audio.unknownWords);
        state = (
          target: target,
          isPlaying: true,
          unknownWords: heard.length > known ? [...heard] : const [],
        );
        // Tạo câu sau trong lúc phát câu này để hai câu liền nhau.
        var isReady = true;
        if (i + 1 < clips.length) {
          isReady = false;
          next = clips[i + 1](_job(turn));
          // Lỗi của câu sau chỉ báo khi tới lượt nó.
          next.whenComplete(() => isReady = true).ignore();
        }
        final isFinished = await _player.play(audio);
        if (!_isCurrent(turn)) return;
        if (!isFinished) {
          // Bị cuộc gọi hoặc app khác ngắt: câu sau không còn ai nghe.
          _engine.cancel(_job(turn));
          return;
        }
        if (!isReady) {
          state = (target: target, isPlaying: false, unknownWords: const []);
        }
      }
    } on Exception {
      // Lỗi của lần bấm đã bị thay thế là do chính app ngắt nó.
      if (_isCurrent(turn)) rethrow;
    } finally {
      release?.call();
      if (_isCurrent(turn)) {
        _turn = null;
        state = null;
      }
    }
  }

  Future<void> stop() async {
    if (_turn == null) return;
    _cancel();
    state = null;
    await _player.stop();
  }

  /// Như [stop], nhưng chỉ khi đang nghe chữ của bài.
  Future<void> stopText() async {
    if (ref.mounted && state?.target is PreviewText) await stop();
  }

  void _cancel() {
    if (_turn case final turn?) _engine.cancel(_job(turn));
    _turn = null;
  }

  bool _isCurrent(int turn) => ref.mounted && _turn == turn;

  static String _job(int turn) => 'voice-preview-$turn';
}

/// Các câu đọc được của [target], kèm khoảng nghỉ trước từng câu. Lượt dài được
/// tách và chuẩn hoá ở isolate khác.
Future<List<(Duration, ScriptSentence)>> _prepare(
  PreviewText target,
  Accent accent,
  ReadingDictionary dictionary,
) async {
  final (:text, :tags, id: _, voiceId: _, speed: _) = target;
  return text.length <= maxInstantLength
      ? _readText(text, tags, accent, dictionary)
      : Isolate.run(() => _readText(text, tags, accent, dictionary));
}

List<(Duration, ScriptSentence)> _readText(
  String text,
  TagOptions options,
  Accent accent,
  ReadingDictionary dictionary,
) {
  checkTags(text);
  final sentences = <(Duration, ScriptSentence)>[];
  var pause = Duration.zero;
  for (final part in splitSentences(text)) {
    final sentence = readSentence(
      part,
      options: options,
      accent: accent,
      dictionary: dictionary,
    );
    if (sentence.parts.isNotEmpty) {
      pause += sentence.parts.first.before;
      sentences.add((sentences.isEmpty ? Duration.zero : pause, sentence));
      pause = Duration.zero;
    }
    pause += sentence.pauseAfter;
  }
  return sentences;
}

final voicePreviewProvider =
    NotifierProvider.autoDispose<VoicePreview, VoicePreviewState?>(
      VoicePreview.new,
    );

enum VoicePlayback { idle, preparing, playing }

/// Tình trạng nghe thử của riêng [target]; chỉ vẽ lại khi nó đổi.
VoicePlayback watchPlayback(WidgetRef ref, Object? target) => ref.watch(
  voicePreviewProvider.select(
    (preview) => preview == null || preview.target != target
        ? VoicePlayback.idle
        : preview.isPlaying
        ? VoicePlayback.playing
        : VoicePlayback.preparing,
  ),
);

/// Dừng nghe thử nếu đang nghe. Dùng khi đóng một bảng trượt: tab Giọng đọc ở
/// phía dưới có thể vẫn giữ trình nghe thử sống.
void stopVoicePreview(ProviderContainer container) =>
    unawaited(container.read(voicePreviewProvider.notifier).stop());

/// Nghe thử và báo lỗi, dùng chung cho màn Giọng đọc và các bảng chọn giọng.
mixin VoicePreviewing<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  void showPreviewMessage(String message);

  /// Gọi trong `build`: báo từ lạ của câu vừa bắt đầu phát.
  void listenForUnknownWords() {
    ref.listen(voicePreviewProvider, (_, preview) {
      // Bảng khác đang mở phía trên thì bảng đó báo.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      if (preview case (
        target: _,
        isPlaying: true,
        unknownWords: [_, ...] && final words,
      )) {
        showPreviewMessage(
          AppLocalizations.of(context).ttsUnknownWords(words.join(', ')),
        );
      }
    });
  }

  Future<void> togglePreview(
    String voiceId,
    String text, {
    int speed = normalSpeed,
    TagOptions tags = const TagOptions(),
  }) => _report(
    (preview) => preview.toggle(voiceId, text, speed: speed, tags: tags),
  );

  /// Nghe thử một mục của từ điển bằng [voice], mặc định là giọng đầu tiên của
  /// gói đang dùng.
  Future<void> toggleReadingPreview(
    ReadingPreview target, {
    TtsVoice? voice,
  }) async {
    final pack = ref.read(activeVoicePackProvider);
    if (pack == null) {
      return showPreviewMessage(AppLocalizations.of(context).previewNoPack);
    }
    final reader = voice?.pack == pack
        ? voice!
        : ttsVoices.firstWhere((voice) => voice.pack == pack);
    await _report((preview) => preview.toggleReading(target, reader));
  }

  Future<void> _report(
    Future<void> Function(VoicePreview preview) toggle,
  ) async {
    final l10n = AppLocalizations.of(context);
    String? error;
    try {
      await toggle(ref.read(voicePreviewProvider.notifier));
    } on TtsException catch (e) {
      error = ttsErrorMessage(l10n, e);
    } on Exception {
      error = l10n.voicesPlayFailed;
    }
    if (error != null && mounted) showPreviewMessage(error);
  }
}

/// Nghe thử chữ của bài ngay trên màn soạn. Chỉ đụng tới [PreviewText], không
/// đụng tới giọng đang nghe ở bảng trượt phía trên.
mixin TextPreviewing<T extends ConsumerStatefulWidget> on VoicePreviewing<T> {
  VoicePreview? _preview;

  /// Gọi trong `build`. Dừng khi chữ đang nghe không còn trong [shown] (vừa bị
  /// sửa, xoá, đổi giọng), hoặc khi màn này bị màn khác che.
  void watchTextPreview(Iterable<PreviewText> shown) {
    listenForUnknownWords();
    _preview = ref.watch(voicePreviewProvider.notifier);
    final isCovered = !(ModalRoute.isCurrentOf(context) ?? true);
    final target = ref.read(voicePreviewProvider)?.target;
    if (target is! PreviewText) return;
    if (!isCovered && shown.contains(target)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(voicePreviewProvider)?.target == target) {
        stopTextPreview();
      }
    });
  }

  Future<void> toggleTextPreview(PreviewText target) async {
    final pack = ref.read(activeVoicePackProvider);
    final voice = findTtsVoice(target.voiceId ?? '');
    // Gói vừa đổi mà giọng quy đổi chưa kịp tính lại thì cũng chưa đọc được.
    if (voice == null || voice.pack != pack) {
      final l10n = AppLocalizations.of(context);
      return showPreviewMessage(
        pack == null ? l10n.previewNoPack : l10n.previewNoVoice,
      );
    }
    await _report((preview) => preview.toggleText(target, voice));
  }

  /// Gọi được cả khi đang dựng hoặc gỡ widget, lúc chưa được đổi provider.
  void stopTextPreview() => scheduleMicrotask(() => _preview?.stopText());

  @override
  void dispose() {
    // Tab Giọng đọc có thể vẫn giữ trình nghe thử sống.
    stopTextPreview();
    super.dispose();
  }
}
