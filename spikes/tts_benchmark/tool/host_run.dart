// Chạy benchmark trên máy dev Linux để nghe thử và kiểm luồng.
// Số đo ở đây KHÔNG dùng cho Gate 1.
//
//   dart run tool/host_run.dart <thư mục unpacked> <thư mục ra>
import 'dart:io';

import 'package:tts_benchmark/src/models.dart';
import 'package:tts_benchmark/src/result.dart';
import 'package:tts_benchmark/src/runner.dart';
import 'package:tts_benchmark/src/samples.dart';

Future<void> main(List<String> args) async {
  final [models, out] = args;
  final results = <ModelResult>[];
  for (final spec in benchmarkModels) {
    final dir = '$models/${spec.id}';
    for (final MapEntry(key: accent, value: file) in spec.lexicons.entries) {
      final words = lexiconWords(File('$dir/$file').readAsLinesSync());
      final texts = [
        if (accent == Accent.us) ...passageSentences,
        for (final s in samples)
          if (s.accent == accent || spec.lexicons.length == 1) s.spoken,
      ];
      stdout.writeln(
        '${spec.id} $file: ${words.length} từ, '
        'thiếu ${wordsOutside(words, texts.join(' '))}',
      );
    }
    results.add(
      await runBenchmark(
        spec,
        modelDir: dir,
        outDir: '$out/${spec.id}',
        threads: 4,
        releaseBuild: false,
      ),
    );
    if (results.last.error case final error?) stderr.writeln(error);
  }
  stdout.writeln(
    markdownTable([
      DeviceReport(
        device: 'Máy dev',
        os: Platform.operatingSystem,
        ramMb: 0,
        physical: false,
        releaseBuild: false,
        results: results,
      ),
    ]),
  );
  if (results.any((r) => r.status != RunStatus.done)) exitCode = 1;
}
