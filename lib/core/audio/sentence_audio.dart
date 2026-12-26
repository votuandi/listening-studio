import 'dart:async';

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

  /// [sentence] là một câu của bài, chữ gốc; [voice] là giọng thật sự đọc,
  /// [speed] là tốc độ của người đọc tính bằng phần trăm. Lỗi luôn là
  /// [TtsException]. [jobId] và [priority] như ở [TtsEngine.synthesize].
  Future<PcmAudio> load(
    String sentence, {
    required TtsVoice voice,
    required int speed,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) => loadSpoken(
    explain(sentence),
    voice: voice,
    speed: speed,
    jobId: jobId,
    priority: priority,
  );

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

  /// Như [load], với [text] đã là bản đọc từ `explain`. Tạo cả bài thì chuẩn
  /// hoá trước ở isolate khác rồi gọi hàm này. [onSynthesized] được gọi khi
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

final sentenceAudioProvider = Provider<SentenceAudio>((ref) {
  final downloads = ref.watch(voicePackDownloadsProvider);
  return SentenceAudio(
    engine: ref.watch(ttsEngineProvider),
    openCache: () => ref.read(audioCacheStoreProvider.future),
    modelVersion: (pack) => downloads.installedPackage(pack)?.version,
  );
});
