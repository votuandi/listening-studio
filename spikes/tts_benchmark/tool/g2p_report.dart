// Báo cáo từ đọc sai của US-02 trên máy dev; mã thoát 1 khi vượt 2%.
//
//   dart run tool/g2p_report.dart [--loose] [danh sách từ .tsv]
import 'dart:io';

import 'package:tts_benchmark/src/g2p.dart';
import 'package:tts_benchmark/src/g2p_check.dart';
import 'package:tts_benchmark/src/models.dart';

void main(List<String> args) {
  final g2p = G2p.parse(File('assets/g2p/cmudict.dict').readAsStringSync());
  final files = args.where((a) => a != '--loose');
  final list = files.isEmpty ? 'assets/g2p/exam_words.tsv' : files.first;
  final report = G2pReport.run(
    g2p,
    parseWordList(File(list).readAsStringSync()),
    loose: args.contains('--loose'),
  );
  for (final accent in Accent.values) {
    final wrong = report.wrong(accent).map((e) => e.word).toSet();
    stdout.writeln(
      '${accent.name}: sai ${wrong.length}/${report.checked(accent)} '
      '(${(report.errorRate(accent) * 100).toStringAsFixed(1)}%)',
    );
    for (final r in report.rows.where((r) => wrong.contains(r.entry.word))) {
      stdout.writeln(
        '  ${r.entry.word}: ${r.spoken(accent)?.phonemes ?? 'không đọc được'}'
        ' | đúng: ${r.entry.reference(accent)}',
      );
    }
    final sources = <String, int>{};
    for (final r in report.rows) {
      final source = r.spoken(accent)?.source.name ?? 'unreadable';
      sources[source] = (sources[source] ?? 0) + 1;
    }
    stdout.writeln('  nguồn: $sources');
  }
  if (!report.passes) exitCode = 1;
}
