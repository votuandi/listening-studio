// Tạo file nghe mẫu của hai gói giọng cho màn chọn gói (US-06). Đọc bằng G2P
// của US-02, không qua từ điển sinh từ espeak-ng (docs/licenses.md).
//
//   dart run tool/pack_samples.dart <thư mục unpacked> <thư mục ra>
//   ffmpeg -i <ra>/standard.wav -af loudnorm=I=-18:TP=-2,aresample=24000 \
//     -c:a aac -b:a 64k -movflags +faststart ../../assets/samples/standard.m4a
import 'dart:io';

import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'package:tts_benchmark/src/g2p.dart';
import 'package:tts_benchmark/src/models.dart';

const _text = 'Good morning. How can I help you today?';

void main(List<String> args) {
  final [models, out] = args;
  Directory(out).createSync(recursive: true);
  final g2p = G2p.parse(File('assets/g2p/cmudict.dict').readAsStringSync());
  initBindings();
  for (final (name, id, accent) in [
    ('standard', 'kokoro-int8-multi-lang-v1_0', Accent.uk),
    ('light', 'kitten-nano-en-v0_8-int8', Accent.us),
  ]) {
    final model = benchmarkModels.firstWhere((m) => m.id == id);
    final spoken = g2p.sentence(_text, accent);
    if (spoken.unknown.isNotEmpty) {
      throw StateError('Không đọc được ${spoken.unknown}');
    }
    final phonemes = model.family == ModelFamily.kitten
        ? toKittenIpa(spoken.phonemes)
        : spoken.phonemes;
    final tts = model.create('$models/$id', accent: accent, threads: 4);
    final audio = tts.generateWithConfig(
      text: '',
      config: OfflineTtsGenerationConfig(
        sid: model.voices[accent]!.sid,
        phonemeCodepoints: [phonemes.runes.toList()],
      ),
    );
    tts.free();
    if (!writeWave(
      filename: '$out/$name.wav',
      samples: audio.samples,
      sampleRate: audio.sampleRate,
    )) {
      throw FileSystemException('Không ghi được', '$out/$name.wav');
    }
  }
}
