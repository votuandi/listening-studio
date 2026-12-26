import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/app_text_field.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:listening_studio/ui/empty_state.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_app.dart';

Future<void> openComponents(WidgetTester tester, Flavor flavor) async {
  await pumpApp(tester, flavor: flavor);
  GoRouter.of(tester.element(find.byType(NavigationBar))).go('/dev/components');
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bản dev: /dev/components hiện đủ component dùng chung', (
    tester,
  ) async {
    await openComponents(tester, Flavor.dev);

    expect(find.text('Component dùng chung'), findsOneWidget);
    final buttons = tester.widgetList<AppButton>(find.byType(AppButton));
    expect(
      buttons.map((b) => b.variant).toSet(),
      AppButtonVariant.values.toSet(),
    );
    expect(buttons.map((b) => b.size).toSet(), AppButtonSize.values.toSet());
    expect(buttons.where((b) => b.onPressed == null), isNotEmpty);

    final fields = tester.widgetList<AppTextField>(find.byType(AppTextField));
    expect(fields.where((f) => f.error != null), isNotEmpty);
    expect(fields.where((f) => !f.enabled), isNotEmpty);
    expect(fields.where((f) => f.maxLines != 1), isNotEmpty);
    expect(find.byType(DialogueBubble), findsNWidgets(4));
    expect(find.byType(EmptyState), findsOneWidget);

    await tapVisible(tester, 'Mở bảng trượt');
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();

    for (final (label, close) in [
      ('Mở hộp thoại xác nhận', 'Huỷ'),
      ('Mở hộp thoại xoá', 'Huỷ'),
      ('Mở hộp thoại hai lựa chọn', 'Lựa chọn khác'),
    ]) {
      await tapVisible(tester, label);
      expect(find.byType(AlertDialog), findsOneWidget, reason: label);
      await tester.tap(find.text(close));
      await tester.pumpAndSettle();
    }

    await tapVisible(tester, 'Hiện thông báo');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Hiện thông báo có nút');
    expect(find.byType(SnackBarAction), findsOneWidget);
  });

  testWidgets('bản dev: vào từ tab Cài đặt và quay lại được', (tester) async {
    await pumpApp(tester, flavor: Flavor.dev);
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem component'));
    await tester.pumpAndSettle();
    expect(find.text('Component dùng chung'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Xem component'), findsOneWidget);
  });

  testWidgets('bản prod: không có trang, không có lối vào', (tester) async {
    await openComponents(tester, Flavor.prod);
    expect(tester.takeException(), isNull);
    expect(find.text('Component dùng chung'), findsNothing);
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);

    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Gói giọng đọc'), findsOneWidget);
    expect(find.text('Xem component'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn 320 dp, chữ gấp đôi, nền ${brightness.name}: không tràn', (
      tester,
    ) async {
      setScreen(tester, const Size(320, 640), textScale: 2);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openComponents(tester, Flavor.dev);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
