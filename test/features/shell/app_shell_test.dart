import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

Finder tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Finder tabIcon(IconData icon) => find.descendant(
  of: find.byType(NavigationBar),
  matching: find.byIcon(icon),
);

double scrollOffset(WidgetTester tester) => tester
    .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
    .position
    .pixels;

void main() {
  testWidgets('mở app vào tab Thư viện với trạng thái rỗng', (tester) async {
    await pumpApp(tester);

    expect(find.text('Thư viện bài nghe'), findsOneWidget);
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });

  testWidgets('chuyển qua cả 3 tab, icon tab đang chọn được tô đậm', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(tabIcon(Icons.menu_book), findsOneWidget);
    expect(tabIcon(Icons.mic_none_outlined), findsOneWidget);

    await tester.tap(tab('Giọng đọc'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có giọng đọc nào'), findsOneWidget);
    expect(find.text('Chưa có bài nghe nào'), findsNothing);
    expect(tabIcon(Icons.mic), findsOneWidget);
    expect(tabIcon(Icons.menu_book), findsNothing);

    await tester.tap(tab('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Gói giọng đọc'), findsOneWidget);
    expect(tabIcon(Icons.settings), findsOneWidget);

    await tester.tap(tab('Thư viện'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
  });

  testWidgets('mỗi tab giữ vị trí cuộn riêng khi quay lại', (tester) async {
    // Màn thấp, bản dev, để nội dung hiện có của cả ba tab cuộn được.
    setScreen(tester, const Size(390, 260));
    await pumpApp(tester, flavor: Flavor.dev);

    final offsets = <String, double>{};
    for (final (label, drag) in [
      ('Thư viện', 60.0),
      ('Giọng đọc', 40.0),
      ('Cài đặt', 20.0),
    ]) {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(scrollOffset(tester), 0, reason: '$label chưa cuộn');
      await tester.dragFrom(const Offset(195, 150), Offset(0, -20 - drag));
      await tester.pumpAndSettle();
      offsets[label] = scrollOffset(tester);
      expect(offsets[label], greaterThan(0), reason: label);
    }
    expect(offsets.values.toSet(), hasLength(3));

    for (final label in ['Thư viện', 'Giọng đọc', 'Cài đặt']) {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(scrollOffset(tester), offsets[label], reason: label);
    }
  });

  testWidgets('theme đổi theo cài đặt sáng/tối của hệ thống', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Brightness shown() =>
        Theme.brightnessOf(tester.element(find.text('Chưa có bài nghe nào')));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await pumpApp(tester);
    expect(shown(), Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(shown(), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);
  });

  testWidgets('máy đặt tiếng Anh vẫn hiện tiếng Việt', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await pumpApp(tester);

    expect(tab('Thư viện'), findsOneWidget);
    final context = tester.element(find.byType(NavigationBar));
    expect(MaterialLocalizations.of(context).cancelButtonLabel, 'Huỷ');
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'màn hẹp 320 dp, chữ gấp đôi, nền ${brightness.name}: không tràn, đọc được',
      (tester) async {
        setScreen(tester, const Size(320, 640), textScale: 2);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpApp(tester);

        for (final label in ['Thư viện', 'Giọng đọc', 'Cài đặt']) {
          await tester.tap(tab(label));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: label);
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        }
      },
    );
  }
}
