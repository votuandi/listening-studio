import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart';

import '../../domain/voice_pack.dart';
import 'g2p.dart';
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
    final audio = _tts!.generateWithConfig(
      text: '',
      config: OfflineTtsGenerationConfig(
        sid: voice.speaker,
        speed: speed,
        phonemeCodepoints: [phonemesFor(_g2p, text, voice)],
      ),
    );
    if (audio.samples.isEmpty) throw const TtsFailedException('no audio');
    if (audio.sampleRate != PcmAudio.sampleRate) {
      throw TtsFailedException('sample rate ${audio.sampleRate}');
    }
    return PcmAudio(audio.samples);
  }

  @override
  void dispose() => _tts?.free();
}

/// Âm vị của [text] cho model của [voice], dạng mã Unicode. Phải chặn độ dài ở
/// đây: model gặp câu quá dài thì dừng cả tiến trình, Dart không bắt được.
List<int> phonemesFor(G2p g2p, String text, TtsVoice voice) {
  final spoken = g2p.sentence(text, voice.accent);
  if (spoken.unknown.isNotEmpty) {
    throw TtsUnreadableWordsException(spoken.unknown);
  }
  final phonemes = switch (voice.pack) {
    VoicePack.standard => spoken.phonemes,
    VoicePack.light => toKittenIpa(spoken.phonemes),
  };
  final codepoints = phonemes.runes.toList();
  if (codepoints.length > ttsMaxPhonemes) {
    throw const TtsTextTooLongException();
  }
  return codepoints;
}
