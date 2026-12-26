import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:text_prep/text_prep.dart';

import '../../domain/lesson_settings.dart';
import '../../domain/voice_pack.dart';
import '../models/voice_pack_status.dart';
import '../tts/tts_backend.dart';
import '../tts/tts_engine.dart';
import '../tts/tts_providers.dart';
import '../tts/tts_voices.dart';
import 'audio_cache.dart';

/// Âm thanh của từng câu trong bài: có trong cache thì lấy ra, chưa có thì nhờ
/// engine đọc rồi ghi vào cache. Cache hỏng chỉ làm mất phần tiết kiệm, không
/// làm hỏng việc đọc.
class SentenceAudio {
  SentenceAudio({
    required this._engine,
    required this._openCache,
    required this._modelVersion,
  });

  final TtsEngine _engine;
  final Future<AudioCacheStore> Function() _openCache;

  /// Phiên bản đang cài của một gói, null khi chưa cài.
  final String? Function(VoicePack pack) _modelVersion;

  /// Câu đang đọc hoặc đang ghi vào cache, theo khoá cache.
  final _pending = <String, ({Future<PcmAudio> audio, TtsPriority priority})>{};

  /// [sentence] là một câu của bài; [voice] là giọng thật sự đọc,
  /// [speed] là tốc độ của người đọc tính bằng phần trăm. Lỗi luôn là
  /// [TtsException]. [jobId] và [priority] như ở [TtsEngine.synthesize].
  /// Câu có tag được đọc và lưu cache theo từng phần rồi nối lại; [before] như
  /// ở [readParts].
  /// [onSynthesized] như ở [loadSpoken].
  Future<PcmAudio> load(
    ScriptSentence sentence, {
    required TtsVoice voice,
    required int speed,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
    Duration before = Duration.zero,
    void Function()? onSynthesized,
  }) => readParts(
    sentence,
    before: before,
    (text) => loadSpoken(
      text,
      voice: voice,
      speed: speed,
      jobId: jobId,
      priority: priority,
      onSynthesized: onSynthesized,
    ),
  );

  /// Khoá cache của mọi phần trong [sentence], rỗng khi gói của [voice] chưa
  /// cài.
  List<String> keysOf(
    ScriptSentence sentence, {
    required TtsVoice voice,
    required int speed,
  }) => [
    for (final part in sentence.parts)
      ?keyOf(part.text, voice: voice, speed: speed),
  ];

  /// Khoá cache của câu có bản đọc [text], null khi gói của [voice] chưa cài.
  String? keyOf(String text, {required TtsVoice voice, required int speed}) {
    final version = _modelVersion(voice.pack);
    if (version == null) return null;
    return audioCacheKey(
      spokenText: text,
      voiceId: voice.id,
      speed: speed / normalSpeed,
      modelId: voice.pack.modelId,
      modelVersion: version,
    );
  }

  /// Các khoá trong [keys] đã có trong cache; rỗng khi không mở được cache.
  Future<Set<String>> known(Iterable<String> keys) async {
    try {
      return await (await _openCache()).known(keys);
    } on Object {
      return const {};
    }
  }

  /// Giữ các câu có khoá [keys] trong cache cho đến khi gọi hàm trả về, để việc
  /// dọn cache không xoá câu sắp dùng.
  Future<void Function()> hold(Iterable<String> keys) async {
    try {
      return await (await _openCache()).hold(keys);
    } on Object {
      return () {};
    }
  }

  /// Như [load], cho một phần của câu có bản đọc [text]. [onSynthesized] được gọi khi
  /// model vừa đọc câu này cho chính lời gọi đó, không lấy từ cache.
  Future<PcmAudio> loadSpoken(
    String text, {
    required TtsVoice voice,
    required int speed,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
    void Function()? onSynthesized,
  }) async {
    final version = _modelVersion(voice.pack);
    final key = keyOf(text, voice: voice, speed: speed);
    if (version == null || key == null) {
      throw const TtsVoiceUnavailableException();
    }
    // Bấm nghe lại khi lần trước còn đang đọc thì dùng chung kết quả. Không chờ
    // yêu cầu kém ưu tiên hơn vì nó có thể nằm cuối hàng đợi.
    while (true) {
      final pending = _pending[key];
      if (pending == null || pending.priority.index > priority.index) break;
      try {
        return await pending.audio;
      } on TtsCancelledException {
        // Lần trước bị huỷ trước khi tới lượt đọc.
        _forget(key, pending.audio);
      }
    }
    var isNew = false;
    final audio = () async {
      if (await _read(key) case final cached?) return cached;
      final audio = await _engine.synthesize(
        text,
        voiceId: voice.id,
        speed: speed / normalSpeed,
        jobId: jobId,
        priority: priority,
      );
      isNew = true;
      onSynthesized?.call();
      return audio;
    }();
    _pending[key] = (audio: audio, priority: priority);
    // Phát được ngay, không đợi ghi xong.
    unawaited(
      audio
          .then((audio) async {
            // Gói vừa được cập nhật thì không biết bản nào đã đọc câu này.
            if (!isNew || _modelVersion(voice.pack) != version) return;
            final cache = await _openCache();
            await cache.write(key, audio, modelId: voice.pack.modelId);
          })
          // Người gọi nhận lỗi đọc qua `audio`; lỗi ghi thì lần sau đọc lại.
          .catchError((Object _) {})
          .whenComplete(() => _forget(key, audio)),
    );
    return audio;
  }

  void _forget(String key, Future<PcmAudio> audio) {
    if (identical(_pending[key]?.audio, audio)) _pending.remove(key);
  }

  Future<PcmAudio?> _read(String key) async {
    try {
      return await (await _openCache()).read(key);
    } on Object {
      return null;
    }
  }
}

/// Đọc từng phần của [sentence] bằng [read] rồi nối lại với đúng khoảng lặng
/// giữa các phần, và [before] im lặng ở đầu. `[pause N]` ở đầu và cuối câu không
/// nằm trong kết quả. Phần
/// không đọc được thì bỏ và báo là từ lạ, trừ khi cả câu không đọc được. Từ nằm
/// trong cách đọc của từ điển phát âm thì không báo.
Future<PcmAudio> readParts(
  ScriptSentence sentence,
  Future<PcmAudio> Function(String text) read, {
  Duration before = Duration.zero,
}) async {
  final parts = sentence.parts;
  if (parts.isEmpty) throw const TtsNothingToReadException();
  if (parts.length == 1 && before == Duration.zero) {
    final audio = await read(parts.single.text);
    final words = sentence.withoutKnown(audio.unknownWords);
    return words.length == audio.unknownWords.length
        ? audio
        : PcmAudio(audio.samples, unknownWords: words);
  }
  final clips = <JoinClip>[];
  final unknownWords = <String>{};
  TtsException? failure;
  var silence = Duration.zero;
  for (final part in parts) {
    silence += part.before;
    try {
      final audio = await read(part.text);
      unknownWords.addAll(audio.unknownWords);
      clips.add((
        silence: samplesOf(clips.isEmpty ? before : silence),
        samples: audio.samples,
      ));
      silence = Duration.zero;
    } on TtsUnreadableWordsException catch (error) {
      unknownWords.addAll(error.words);
      failure ??= error;
    } on TtsNothingToReadException catch (error) {
      failure ??= error;
    }
  }
  if (clips.isEmpty) throw failure!;
  return PcmAudio(
    await _join(clips),
    unknownWords: sentence.withoutKnown([...unknownWords]),
  );
}

/// Khoảng nghỉ dài làm đoạn ghép tới cả chục MB, nên không ghép trên main
/// isolate.
Future<Float32List> _join(List<JoinClip> clips) =>
    Isolate.run(() => joinClips(clips, PcmAudio.sampleRate));

/// Số mẫu im lặng của [duration].
int samplesOf(Duration duration) =>
    duration.inMilliseconds * PcmAudio.sampleRate ~/ 1000;

final sentenceAudioProvider = Provider<SentenceAudio>((ref) {
  final downloads = ref.watch(voicePackDownloadsProvider);
  return SentenceAudio(
    engine: ref.watch(ttsEngineProvider),
    openCache: () => ref.read(audioCacheStoreProvider.future),
    modelVersion: (pack) => downloads.installedPackage(pack)?.version,
  );
});
