import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tts_benchmark/main.dart' as app;
import 'package:tts_benchmark/src/models.dart';
import 'package:tts_benchmark/src/result.dart';

/// Đi hết user journey với model thật. Kiểm luồng, không kiểm tốc độ.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('đo mọi model rồi phát một mẫu', (tester) async {
    final docs = await getApplicationDocumentsDirectory();
    final saved = File('${docs.path}/benchmark.json');
    if (saved.existsSync()) saved.deleteSync();

    app.main();
    Future<void> waitFor(bool Function() ready, Duration limit) async {
      final watch = Stopwatch()..start();
      while (!ready()) {
        if (watch.elapsed > limit) fail('Quá $limit');
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    final button = find.widgetWithText(FilledButton, 'Benchmark');
    await waitFor(
      () => button.evaluate().isNotEmpty,
      const Duration(minutes: 5),
    );
    for (final m in benchmarkModels) {
      expect(find.text(m.label), findsOneWidget);
    }

    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.textContaining('Đang đo'), findsOneWidget);
    await waitFor(
      () => find.textContaining('Đang đo').evaluate().isEmpty,
      const Duration(minutes: 25),
    );

    final report = DeviceReport.fromJson(
      jsonDecode(saved.readAsStringSync()) as Map<String, dynamic>,
    );
    debugPrint(markdownTable([report]));
    expect(report.results.map((r) => r.status), everyElement(RunStatus.done));
    expect(report.results, hasLength(benchmarkModels.length));
    for (final r in report.results) {
      expect(r.samples, hasLength(10));
      for (final s in r.samples) {
        expect(File(s.file!).lengthSync(), greaterThan(10000));
      }
    }

    final play = find.byTooltip('Nghe 01-plain');
    await tester.scrollUntilVisible(play.first, 200);
    await tester.tap(play.first);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Lỗi:'), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 40)));
}
