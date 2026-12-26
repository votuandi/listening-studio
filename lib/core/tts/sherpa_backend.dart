import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'package:text_prep/text_prep.dart';

import '../../domain/voice_pack.dart';
import 'tts_backend.dart';
import 'tts_config.dart';
import 'tts_voices.dart';

/// Kokoro hoặc Kitten đã cài ở [modelDir].
class SherpaBackendSpec implements TtsBackendSpec {
  const SherpaBackendSpec({
    required this.pack,
    required this.modelDir,
    required this.dictionary,
    required this.threads,
  });

  final VoicePack pack;

  /// Có `*.onnx`, `voices.bin`, `tokens.txt` (`docs/model-manifest.md`). Đường
  /// dẫn chứa phiên bản gói nên đổi phiên bản là nạp lại.
  final String modelDir;

  /// CMUdict nén gzip.
  final Uint8List dictionary;
  final int threads;

  @override
  String get key => modelDir;

  @override
  TtsBackend create() => _SherpaBackend(this);
}

class _SherpaBackend implements TtsBackend {
  _SherpaBackend(this._spec);

  final SherpaBackendSpec _spec;
  late final G2p _g2p;
  OfflineTts? _tts;

  @override
  void load() {
    _g2p = G2p.parse(utf8.decode(gzip.decode(_spec.dictionary)));
    final dir = _spec.modelDir;
    final onnx = Directory(dir)
        .listSync()
        .firstWhere((file) => p.extension(file.path) == '.onnx')
        .path;
    final voices = p.join(dir, 'voices.bin');
    final tokens = p.join(dir, 'tokens.txt');
    initBindings();
    // Không có lexicon: engine chỉ nhận âm vị do [G2p] tạo.
    _tts = OfflineTts(
      OfflineTtsConfig(
        model: switch (_spec.pack) {
          VoicePack.standard => OfflineTtsModelConfig(
            kokoro: OfflineTtsKokoroModelConfig(
              model: onnx,
              voices: voices,
              tokens: tokens,
            ),
            numThreads: _spec.threads,
            debug: false,
          ),
          VoicePack.light => OfflineTtsModelConfig(
            kitten: OfflineTtsKittenModelConfig(
              model: onnx,
              voices: voices,
              tokens: tokens,
            ),
            numThreads: _spec.threads,
            debug: false,
          ),
        },
      ),
    );
  }

  @override
  PcmAudio synthesize(String text, String voiceId, double speed) {
    final voice = findTtsVoice(voiceId);
    if (voice == null || voice.pack != _spec.pack) {
      throw const TtsVoiceUnavailableException();
    }
    final (:parts, :unknownWords) = phonemesFor(_g2p, text, voice);
    final samples = [
      for (final part in parts) _generate(part, voice.speaker, speed),
    ];
    return PcmAudio(
      samples.length == 1
          ? samples.single
          : Float32List.fromList([for (final part in samples) ...part]),
      unknownWords: unknownWords,
    );
  }

  Float32List _generate(List<int> phonemes, int speaker, double speed) {
    final audio = _tts!.generateWithConfig(
      text: '',
      config: OfflineTtsGenerationConfig(
        sid: speaker,
        speed: speed,
        phonemeCodepoints: [phonemes],
      ),
    );
    if (audio.samples.isEmpty) throw const TtsFailedException('no audio');
    if (audio.sampleRate != PcmAudio.sampleRate) {
      throw TtsFailedException('sample rate ${audio.sampleRate}');
    }
    return audio.samples;
  }

  @override
  void dispose() => _tts?.free();
}

/// Âm vị của [text] cho model của [voice], dạng mã Unicode, cắt thành các phần
/// không quá [ttsMaxPhonemes]. Phải chặn độ dài ở đây: model gặp câu quá dài thì
/// dừng cả tiến trình, Dart không bắt được.
({List<List<int>> parts, List<String> unknownWords}) phonemesFor(
  G2p g2p,
  String text,
  TtsVoice voice,
) {
  final spoken = g2p.sentence(text, voice.accent);
  final phonemes = switch (voice.pack) {
    VoicePack.standard => spoken.phonemes,
    VoicePack.light => toKittenIpa(spoken.phonemes),
  };
  final parts = splitPhonemes(phonemes, ttsMaxPhonemes);
  if (parts.isEmpty) throw TtsUnreadableWordsException(spoken.unknown);
  return (
    parts: [for (final part in parts) part.runes.toList()],
    unknownWords: spoken.unknown,
  );
}
