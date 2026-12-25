import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

double _offset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
    .position
    .pixels;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('đi qua 3 tab, tab Thư viện giữ vị trí cuộn', (tester) async {
    // Chữ rất lớn để nội dung hiện có dài hơn màn hình và cuộn được.
    tester.platformDispatcher.textScaleFactorTestValue = 6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(tester);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
    await tester.pumpAndSettle();
    final offset = _offset(tester);
    expect(offset, greaterThan(0));

    await tester.tap(_tab('Giọng đọc'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có giọng đọc nào'), findsOneWidget);

    await tester.tap(_tab('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có mục cài đặt nào'), findsOneWidget);

    await tester.tap(_tab('Thư viện'));
    await tester.pumpAndSettle();
    expect(_offset(tester), offset);
  });

  testWidgets('giao diện theo chế độ sáng/tối của hệ thống', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await openApp(tester);

    for (final brightness in [Brightness.dark, Brightness.light]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      expect(
        Theme.brightnessOf(tester.element(find.byType(NavigationBar))),
        brightness,
      );
    }
  });

  testWidgets('bản dev mở trang component từ tab Cài đặt', (tester) async {
    await openApp(tester);
    await tester.tap(_tab('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem component'));
    await tester.pumpAndSettle();
    expect(find.text('Component dùng chung'), findsOneWidget);
  });
}
