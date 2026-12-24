// Đọc từng từ của danh sách đề thi bằng Kokoro để tool/g2p_transcribe.py chép lại.
//
//   dart run tool/g2p_audio.dart <thư mục unpacked> <thư mục ra> [--lexicon] [từ…]
//
// --lexicon đọc bằng từ điển kèm gói Kokoro thay cho G2P, để đối chứng.
import 'dart:io';

import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'package:tts_benchmark/src/g2p.dart';
import 'package:tts_benchmark/src/g2p_check.dart';
import 'package:tts_benchmark/src/g2p_speech.dart';
import 'package:tts_benchmark/src/models.dart';

void main(List<String> args) {
  final lexicon = args.contains('--lexicon');
  final [models, out, ...only] = args.where((a) => a != '--lexicon').toList();
  final g2p = G2p.parse(File('assets/g2p/cmudict.dict').readAsStringSync());
  final words = parseWordList(
    File('assets/g2p/exam_words.tsv').readAsStringSync(),
  ).map((e) => e.word).where((w) => only.isEmpty || only.contains(w));
  initBindings();
  for (final accent in Accent.values) {
    final dir = Directory('$out/${accent.name}')..createSync(recursive: true);
    final tts = kokoro.create(
      '$models/${kokoro.id}',
      accent: accent,
      threads: 4,
    );
    for (final word in words) {
      final text = 'Please write the word $word on the board.';
      final file = '${dir.path}/$word.wav';
      if (lexicon) {
        final audio = tts.generateWithConfig(
          text: text,
          config: OfflineTtsGenerationConfig(sid: kokoro.voices[accent]!.sid),
        );
        writeWave(
          filename: file,
          samples: audio.samples,
          sampleRate: audio.sampleRate,
        );
        continue;
      }
      final spoken = g2p.sentence(text, accent);
      if (spoken.unknown.isNotEmpty) {
        throw StateError('Không đọc được ${spoken.unknown}');
      }
      speakPhonemes(tts, spoken.phonemes, accent, file);
    }
    tts.free();
  }
}
