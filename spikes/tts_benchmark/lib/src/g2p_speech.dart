/// Đọc âm vị của [G2p] bằng Kokoro, không qua từ điển của sherpa-onnx.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:sherpa_onnx/sherpa_onnx.dart';

import 'models.dart';

final kokoro = benchmarkModels.firstWhere(
  (m) => m.family == ModelFamily.kokoro,
);

/// Ghi [phonemes] thành WAV. Đổi giọng vùng không phải nạp lại engine vì từ
/// điển của engine không được dùng.
void speakPhonemes(
  OfflineTts tts,
  String phonemes,
  Accent accent,
  String file,
) {
  final audio = tts.generateWithConfig(
    text: '',
    config: OfflineTtsGenerationConfig(
      sid: kokoro.voices[accent]!.sid,
      phonemeCodepoints: [phonemes.runes.toList()],
    ),
  );
  if (audio.samples.isEmpty) throw StateError('Không sinh audio: $phonemes');
  if (!writeWave(
    filename: file,
    samples: audio.samples,
    sampleRate: audio.sampleRate,
  )) {
    throw FileSystemException('Không ghi được', file);
  }
}

/// Nạp Kokoro trong isolate riêng, đọc một lần rồi giải phóng.
Future<void> speakOnce({
  required String modelDir,
  required String phonemes,
  required Accent accent,
  required String file,
}) => Isolate.run(() {
  initBindings();
  final tts = kokoro.create(modelDir, accent: accent, threads: 4);
  try {
    speakPhonemes(tts, phonemes, accent, file);
  } finally {
    tts.free();
  }
});
