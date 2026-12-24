import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tts_benchmark/main.dart';
import 'package:tts_benchmark/src/models.dart';
import 'package:tts_benchmark/src/result.dart';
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
