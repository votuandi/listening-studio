import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tts_benchmark/main.dart';
import 'package:tts_benchmark/src/models.dart';
import 'package:tts_benchmark/src/result.dart';
import 'package:tts_benchmark/src/runner.dart';
import 'package:tts_benchmark/src/samples.dart';

Synthesis _s(double elapsed, double audio, {String id = 'p', String? file}) =>
    Synthesis(
      id: id,
      voice: 'v',
      elapsedMs: elapsed,
      audioMs: audio,
      file: file,
    );

DeviceReport _report({
  required bool physical,
  required bool release,
  RunStatus status = RunStatus.done,
}) => DeviceReport(
  device: 'Máy A',
  os: 'Android 15',
  ramMb: 4096,
  physical: physical,
  releaseBuild: release,
  results: [
    ModelResult(
      modelId: 'm',
      threads: 4,
      modelBytes: 10 * 1024 * 1024,
      releaseBuild: release,
      status: status,
      loadMs: 1200,
      baselineRss: 100 * 1024 * 1024,
      peakRss: 400 * 1024 * 1024,
      passages: [_s(300, 1000), _s(900, 1000), _s(500, 1000)],
      samples: [_s(1, 2, id: '01-plain', file: '/a.wav')],
    ),
  ],
);

void main() {
  test('đoạn đo có đúng 100 từ', () {
    expect(wordsOf(passageSentences.join(' ')), hasLength(100));
  });

  test('10 mẫu gồm 5 thường, 2 số, 1 đánh vần, 2 Anh-Anh', () {
    int count(SampleKind k) => samples.where((s) => s.kind == k).length;
    expect(samples, hasLength(10));
    expect(samples.map((s) => s.id).toSet(), hasLength(10));
    expect(SampleKind.values.map(count), [5, 2, 1, 2]);
    for (final s in samples) {
      expect(s.accent == Accent.uk, s.kind == SampleKind.british);
      expect(s.spoken, isNot(contains(RegExp(r'\d|\$'))), reason: s.id);
    }
  });

  test('từ ngoài từ điển được liệt kê, cả hai định dạng tệp', () {
    final lexicon = lexiconWords([
      '# chú thích',
      'the ð ə',
      "o'clock || ə k l",
    ]);
    expect(wordsOutside(lexicon, "The students, the 3 o'clock."), [
      'students',
      '3',
    ]);
  });

  test('RTF là thời gian sinh chia thời lượng, lấy trung vị', () {
    expect(_s(500, 1000).rtf, 0.5);
    expect(_s(500, 0).rtf, double.infinity);
    expect(_report(physical: true, release: true).results.single.rtf, 0.5);
  });

  test('chỉ máy thật với bản release dùng được cho Gate 1', () {
    expect(_report(physical: true, release: true).countsForGate, isTrue);
    expect(_report(physical: false, release: true).countsForGate, isFalse);
    expect(_report(physical: true, release: false).countsForGate, isFalse);
  });

  test('kết quả bản debug nạp vào bản release không thành số Gate 1', () {
    final json = _report(physical: true, release: false).toJson();
    // Tệp ghi trước khi có cờ riêng: lấy cờ của cả báo cáo.
    for (final r in json['results'] as List) {
      (r as Map).remove('release_build');
    }
    DeviceReport load(Map<String, dynamic> j) => DeviceReport.fromJson(
      jsonDecode(jsonEncode(j)) as Map<String, dynamic>,
    );
    final app = _report(physical: true, release: true);
    app.results
      ..clear()
      ..addAll(load(json).results);
    // App ghi đè tệp bằng báo cáo đã gộp, rồi mở lại.
    for (final report in [app, load(app.toJson())]) {
      expect(markdownTable([report]), contains('| không |'));
      expect(markdownTable([report]), isNot(contains('| có |')));
    }
  });

  test('ghép PCM giữ đúng thứ tự và không tốn RAM ngoài mảng kết quả', () {
    expect(
      joinPcm([
        Float32List.fromList([1, 2]),
        Float32List.fromList([3]),
      ]),
      [1, 2, 3],
    );
    // 40 giây ở 24 kHz là 3,7 MB; danh sách double đóng hộp tốn hàng chục MB.
    final parts = [for (var i = 0; i < 8; i++) Float32List(120000)];
    final before = ProcessInfo.currentRss;
    final all = joinPcm(parts);
    final grown = ProcessInfo.currentRss - before;
    expect(all, hasLength(960000));
    expect(grown, lessThan(10 * 1024 * 1024));
  });

  test('JSON đọc lại cho cùng bảng', () {
    final report = _report(physical: true, release: true);
    final copy = DeviceReport.fromJson(
      jsonDecode(jsonEncode(report.toJson())) as Map<String, dynamic>,
    );
    final table = markdownTable([copy]);
    expect(table, markdownTable([report]));
    expect(table, contains('| 1200 | 0.50 | 100 → 400 | 10 |'));
  });

  test('lần đo bị dừng không in RTF như đã xong', () {
    final table = markdownTable([
      _report(physical: true, release: true, status: RunStatus.running),
    ]);
    expect(table, contains('bị dừng giữa chừng'));
    expect(table, isNot(contains('0.50')));
  });

  testWidgets('thẻ kết quả phát đúng tệp và khoá khi đang đo', (tester) async {
    final played = <String>[];
    Widget card({required bool active}) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ResultCard(
            result: _report(physical: true, release: true).results.single,
            active: active,
            onPlay: played.add,
          ),
        ),
      ),
    );
    await tester.pumpWidget(card(active: true));
    await tester.tap(find.byTooltip('Nghe 01-plain'), warnIfMissed: false);
    expect(played, isEmpty);
    await tester.pumpWidget(card(active: false));
    await tester.tap(find.byTooltip('Nghe 01-plain'));
    expect(played, ['/a.wav']);
    expect(find.text(samples.first.display), findsOneWidget);
  });
}
