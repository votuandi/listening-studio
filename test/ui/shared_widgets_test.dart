import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/theme/app_theme.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/app_sheet.dart';
import 'package:listening_studio/ui/app_text_field.dart';
import 'package:listening_studio/ui/app_toast.dart';
import 'package:listening_studio/ui/confirm_dialog.dart';
import 'package:listening_studio/ui/empty_state.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_app.dart';

/// Nút mở [open] với context nằm dưới Scaffold.
Widget opener(void Function(BuildContext context) open) => Builder(
  builder: (context) =>
      TextButton(onPressed: () => open(context), child: const Text('Mở')),
);

BoxDecoration buttonFace(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: find.byType(AppButton),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

void main() {
  group('AppButton', () {
    testWidgets('nhấn thì lún 4 px và mất gờ, thả ra thì chạy', (tester) async {
      var taps = 0;
      await pumpWithTheme(
        tester,
        AppButton(label: 'Tạo', onPressed: () => taps++),
      );
      final top = tester.getTopLeft(find.text('Tạo')).dy;
      expect(buttonFace(tester).boxShadow, hasLength(2));

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tạo')),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getTopLeft(find.text('Tạo')).dy, top + 4);
      expect(buttonFace(tester).boxShadow, isNull);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.getTopLeft(find.text('Tạo')).dy, top);
    });

    for (final (name, theme) in [
      ('sáng', AppTheme.light),
      ('tối', AppTheme.dark),
    ]) {
      testWidgets('mọi kiểu và cỡ đọc rõ, đủ vùng chạm ở nền $name', (
        tester,
      ) async {
        await pumpWithTheme(
          tester,
          theme: theme,
          Wrap(
            spacing: 24,
            runSpacing: 24,
            children: [
              for (final variant in AppButtonVariant.values)
                AppButton(
                  label: variant.name,
                  variant: variant,
                  icon: Icons.add,
                  onPressed: () {},
                ),
              for (final size in AppButtonSize.values)
                AppButton(label: size.name, size: size, onPressed: () {}),
            ],
          ),
        );
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      });
    }

    testWidgets('không có onPressed thì nút bị tắt', (tester) async {
      await pumpWithTheme(
        tester,
        const AppButton(label: 'Tạo', onPressed: null),
      );
      expect(
        tester.getSemantics(find.byType(FilledButton)),
        isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
      );
    });
  });

  testWidgets('AppTextField: nhập được, đọc nhãn, lỗi thay dòng gợi ý', (
    tester,
  ) async {
    String? typed;
    Widget field({String? error}) => AppTextField(
      label: 'Tên bài nghe',
      helper: 'Mặc định',
      error: error,
      onChanged: (value) => typed = value,
    );
    await pumpWithTheme(tester, field());
    await tester.enterText(find.byType(TextField), 'Hotel');
    expect(typed, 'Hotel');
    expect(find.text('Mặc định'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(TextField)).label,
      contains('Tên bài nghe'),
    );

    await pumpWithTheme(tester, field(error: 'Không được để trống'));
    expect(find.text('Không được để trống'), findsOneWidget);
    expect(find.text('Mặc định'), findsNothing);
  });

  group('showConfirmDialog', () {
    Future<List<bool>> openDialog(WidgetTester tester) async {
      final results = <bool>[];
      await pumpWithTheme(
        tester,
        opener(
          (context) async => results.add(
            await showConfirmDialog(
              context,
              title: 'Xoá "Hotel booking"?',
              message: 'Bài nghe và cache audio sẽ bị xoá.',
              confirmLabel: 'Xoá',
              icon: Icons.delete_outline,
              destructive: true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      expect(find.text('Xoá "Hotel booking"?'), findsOneWidget);
      return results;
    }

    testWidgets('bấm nút xác nhận trả về true', (tester) async {
      final results = await openDialog(tester);
      await tester.tap(find.text('Xoá'));
      await tester.pumpAndSettle();
      expect(results, [true]);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('bấm Huỷ hoặc chạm ra ngoài trả về false', (tester) async {
      final results = await openDialog(tester);
      await tester.tap(find.text('Huỷ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(results, [false, false]);
    });

    testWidgets('không tràn ở màn 320 dp với chữ gấp đôi', (tester) async {
      setScreen(tester, const Size(320, 480), textScale: 2);
      await openDialog(tester);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('showAppSheet: nội dung dài cuộn được, nút Đóng đóng bảng', (
    tester,
  ) async {
    setScreen(tester, const Size(320, 480), textScale: 2);
    await pumpWithTheme(
      tester,
      opener(
        (context) => showAppSheet<void>(
          context,
          title: 'Xuất file',
          subtitle: 'Hotel booking · 5:40',
          builder: (context) =>
              Column(children: [for (var i = 0; i < 40; i++) Text('Dòng $i')]),
        ),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(find.text('Xuất file'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Dòng 39').hitTestable(),
      200,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Xuất file'), findsNothing);
  });

  testWidgets('showAppToast: chạy hành động, tự ẩn dù có nút', (tester) async {
    var undone = 0;
    await pumpWithTheme(
      tester,
      opener(
        (context) => showAppToast(
          context,
          'Đã xoá bài nghe',
          action: (label: 'Hoàn tác', onPressed: () => undone++),
        ),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.text('Đã xoá bài nghe'), findsNothing);

    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(find.text('Đã xoá bài nghe'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Đã xoá bài nghe'), findsNothing);
  });

  testWidgets('EmptyState hiện hành động khi có', (tester) async {
    var created = 0;
    await pumpWithTheme(
      tester,
      EmptyState(
        icon: Icons.headphones_outlined,
        title: 'Chưa có bài nghe nào',
        message: 'Tạo đoạn văn hoặc hội thoại đầu tiên.',
        action: AppButton(label: 'Tạo bài nghe', onPressed: () => created++),
      ),
    );
    await tester.tap(find.text('Tạo bài nghe'));
    expect(created, 1);
  });
}
