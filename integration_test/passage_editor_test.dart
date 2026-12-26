import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

const _text =
    'My name is Tom. I live near York. I get up at 6 a.m. every day.\n\n\n'
    'We have twelve cows.  Is it far? No, it is close.';

void main() {
  initIntegrationTest();

  testWidgets(
    'soạn đoạn văn, xem dạng câu, app bị dừng rồi mở lại còn đủ chữ',
    (tester) async {
      await useDatabaseFile();

      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final body = find.byType(EditableText).last;
      EditableText field() => tester.widget<EditableText>(body);

      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.text('Tạo bài nghe đầu tiên'));
      await tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Đoạn văn'),
        ),
      );
      await waitFor(tester, find.text('Soạn đoạn văn'));
      await tester.pumpAndSettle();
      expect(field().focusNode.hasFocus, isTrue);

      await tester.enterText(body, _text);
      await waitFor(tester, find.text('2 đoạn · 6 câu'));
      await waitFor(tester, find.text('Đã tự lưu'));

      await tap(find.byTooltip('Lựa chọn khác'));
      await tap(find.text('Xem trước dạng câu'));
      await waitFor(tester, find.text('Đoạn 2'));
      expect(find.text('I get up at 6 a.m. every day.'), findsOneWidget);
      expect(
        find.text('Đọc là: I get up at six a.m. every day.'),
        findsOneWidget,
      );
      expect(find.text('6'), findsOneWidget);
      await tap(find.byType(BackButton));

      await closeApp(tester);
      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.textContaining('Bài nghe '));
      await waitFor(tester, find.text('2 đoạn · 6 câu'));
      expect(field().controller.text, _text);

      // Rời màn ngay sau khi gõ, chưa tới lúc tự lưu.
      await tester.enterText(body, 'Hello there.');
      await tester.pump();
      await tap(find.byTooltip('Hoàn tác'));
      expect(field().controller.text, _text);
      await tap(find.byTooltip('Làm lại'));
      await tester.enterText(body, 'Hello there. Bye.');
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await waitFor(tester, find.text('Đoạn văn · 3 từ · ~0:01'));
    },
  );
}
