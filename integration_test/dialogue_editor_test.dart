import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/features/editor/dialogue_composer.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

const _first = 'Good morning, how can I help you?';
const _second = "I'd like to book a room for two nights.";

void main() {
  initIntegrationTest();

  testWidgets(
    'soạn hội thoại: thêm, kéo đổi chỗ, sửa, vuốt xoá, hoàn tác; mở lại app '
    'còn đủ, kể cả lượt gõ dở',
    (tester) async {
      await useDatabaseFile();

      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final line = find.descendant(
        of: find.byType(DialogueComposer),
        matching: find.byType(EditableText),
      );
      EditableText field() => tester.widget<EditableText>(line);
      String speaker() => tester
          .widget<DialogueComposer>(find.byType(DialogueComposer))
          .speaker
          .name;
      Finder turn(int number, String text) => find.byWidgetPredicate(
        (w) => w is DialogueBubble && w.number == number && w.text == text,
      );
      Finder inBubble(String text) => find.descendant(
        of: find.byType(DialogueBubble),
        matching: find.text(text),
      );

      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.text('Tạo bài nghe đầu tiên'));
      await tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Hội thoại'),
        ),
      );
      await waitFor(tester, line);
      expect(speaker(), 'A');

      await tap(line);
      await tester.enterText(line, _first);
      await tester.pump();
      await tap(find.byTooltip('Thêm lượt thoại'));
      await waitFor(tester, turn(1, _first));
      expect(speaker(), 'B');
      expect(field().controller.text, isEmpty);
      expect(field().focusNode.hasFocus, isTrue);

      // Enter của bàn phím ngoài.
      await tester.enterText(line, _second);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await waitFor(tester, turn(2, _second));
      expect(speaker(), 'A');
      expect(tester.widget<DialogueBubble>(turn(1, _first)).alignRight, false);
      expect(tester.widget<DialogueBubble>(turn(2, _second)).alignRight, true);
      expect(find.text('2 lượt'), findsOneWidget);
      expect(find.text('16 từ'), findsOneWidget);

      // Cất bàn phím để thấy cả hai lượt, rồi kéo lượt 2 lên trên lượt 1.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final handles = find.byIcon(Icons.reorder);
      final gesture = await tester.startGesture(
        tester.getCenter(handles.at(1)),
      );
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -15));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await gesture.up();
      await waitFor(tester, turn(1, _second));
      await waitFor(tester, turn(2, _first));

      await tap(inBubble(_first));
      await tester.enterText(line, 'Good evening.');
      await tester.pump();
      await tap(find.byTooltip('Sửa xong'));
      await waitFor(tester, turn(2, 'Good evening.'));

      await tester.fling(inBubble(_second), const Offset(-400, 0), 2000);
      await waitFor(tester, find.text('Đã xoá'));
      await waitFor(tester, turn(1, 'Good evening.'));
      // Không dùng pumpAndSettle: thông báo chỉ hiện 5 giây.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Hoàn tác'));
      await waitFor(tester, turn(1, _second));

      await tester.enterText(line, 'See you to');
      await waitFor(tester, find.text('Đang lưu…'));
      await waitFor(tester, find.text('Đã tự lưu'));

      await closeApp(tester);
      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.textContaining('Bài nghe '));
      await waitFor(tester, turn(1, _second));
      expect(turn(2, 'Good evening.'), findsOneWidget);
      expect(find.byType(DialogueBubble), findsNWidgets(2));
      expect(field().controller.text, 'See you to');
    },
  );
}
