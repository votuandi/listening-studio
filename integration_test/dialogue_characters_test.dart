import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

void main() {
  initIntegrationTest();

  testWidgets(
    'đổi tên, thêm, xoá nhân vật và chuyển lượt; mở lại app còn đúng',
    (tester) async {
      await useDatabaseFile();

      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      // Avatar cũng có chữ cái đầu nên tìm theo nhãn chip, không theo chữ.
      Finder chip(String name) => find.byWidgetPredicate(
        (w) => w is ActionChip && (w.label as Text).data == name,
      );
      Finder inSheet(String text) => find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(text),
      );
      Finder inDialog(String text) => find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(text),
      );
      List<(String, int)> speakers() => [
        for (final b in tester.widgetList<DialogueBubble>(
          find.byType(DialogueBubble),
        ))
          (b.characterName, b.colorIndex),
      ];

      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.text('Tạo bài nghe đầu tiên'));
      await tap(inSheet('Hội thoại'));
      await waitFor(tester, chip('B'));

      await tap(chip('A'));
      await tap(inSheet('Đổi tên'));
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(EditableText),
        ),
        'Receptionist',
      );
      await tap(inDialog('Lưu'));
      await waitFor(tester, chip('Receptionist'));

      await tap(find.byTooltip('Thêm nhân vật'));
      await waitFor(tester, chip('C'));
      await tap(find.byTooltip('Thêm nhân vật'));
      await waitFor(tester, chip('D'));
      expect(find.byTooltip('Thêm nhân vật'), findsNothing);

      // Thanh soạn có test riêng, ở đây ghi thẳng qua repository cho nhanh.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(App)),
      );
      final project =
          (await container.read(projectRepositoryProvider).watchAll().first)
              .single
              .project;
      final cast = await container
          .read(characterRepositoryProvider)
          .getByProject(project.id);
      final segments = container.read(segmentRepositoryProvider);
      for (final speaker in [0, 2, 1, 2, 2]) {
        await segments.create(
          projectId: project.id,
          characterId: cast[speaker].id,
          content: 'Hello.',
        );
      }
      await waitFor(tester, find.text('#5'));

      await tester.ensureVisible(chip('C'));
      await tester.pumpAndSettle();
      await tester.longPress(chip('C'));
      await tester.pumpAndSettle();
      await tap(inSheet('Xoá'));
      expect(
        inDialog('C đang có 3 lượt thoại. Chuyển các lượt này cho:'),
        findsOneWidget,
      );
      await tap(inDialog('B'));
      await tap(inDialog('Xoá'));
      await waitFor(tester, find.byTooltip('Thêm nhân vật'));
      const expected = [
        ('Receptionist', 0),
        ('B', 1),
        ('B', 1),
        ('B', 1),
        ('B', 1),
      ];
      expect(chip('C'), findsNothing);
      expect(speakers(), expected);

      await closeApp(tester);
      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.textContaining('Bài nghe '));
      await waitFor(tester, find.text('#5'));
      expect(speakers(), expected);
      expect(chip('D'), findsOneWidget);
    },
  );
}
