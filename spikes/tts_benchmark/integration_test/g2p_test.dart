import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tts_benchmark/main.dart' as app;

/// User journey của US-02: mở app, kiểm 200 từ, xem báo cáo, nghe một từ.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('báo cáo 200 từ đạt ngưỡng 2% và phát được', (tester) async {
    app.main();
    Future<void> waitFor(bool Function() ready, Duration limit) async {
      final watch = Stopwatch()..start();
      while (!ready()) {
        if (watch.elapsed > limit) fail('Quá $limit');
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    // Chờ chép model xong để nút nghe dùng được.
    await waitFor(
      () =>
          find.widgetWithText(FilledButton, 'Benchmark').evaluate().isNotEmpty,
      const Duration(minutes: 5),
    );
    await tester.tap(find.byTooltip('Thử phát âm'));
    await tester.pumpAndSettle();
    final check = find.widgetWithText(FilledButton, 'Kiểm phát âm');
    await waitFor(
      () =>
          check.evaluate().isNotEmpty &&
          tester.widget<FilledButton>(check).onPressed != null,
      const Duration(minutes: 1),
    );
    await tester.tap(check);
    await tester.pumpAndSettle();
    for (final name in ['Anh-Mỹ', 'Anh-Anh']) {
      final line = tester.widget<Text>(find.textContaining('$name: sai').first);
      debugPrint(line.data);
      expect(line.data, contains('/200 từ'));
    }
    expect(find.text('Đạt ngưỡng 2%'), findsOneWidget);

    final play = find.byTooltip('Nghe student Anh-Anh');
    await tester.scrollUntilVisible(
      play,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(play);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await waitFor(
      () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
      const Duration(minutes: 3),
    );
    expect(find.textContaining('Lỗi:'), findsNothing);
  }, timeout: const Timeout(Duration(minutes: 12)));
}
