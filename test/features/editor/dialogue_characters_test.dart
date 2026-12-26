import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/app/theme/app_theme_extensions.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/features/editor/character_strip.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late CharacterRepository characters;
  late SegmentRepository segments;
  late int projectId;

  setUp(() {
    db = openTestDatabase();
    characters = CharacterRepository(db);
    segments = SegmentRepository(db);
  });

  /// Mở một hội thoại mới. [names] đổi tên, thêm nhân vật sau A và B; [turns]
  /// là số thứ tự nhân vật của từng lượt.
  Future<List<Character>> openDialogue(
    WidgetTester tester, {
    List<String> names = const ['A', 'B'],
    List<int> turns = const [],
  }) async {
    final cast = await runDb(tester, () async {
      final project = await ProjectRepository(db).createNumbered(
        titleFor: (number) => 'Hotel $number',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      projectId = project.id;
      final ready = await characters.getByProject(projectId);
      for (final (i, name) in names.indexed) {
        i < ready.length
            ? await characters.rename(ready[i].id, name)
            : await characters.create(projectId: projectId, name: name);
      }
      final cast = await characters.getByProject(projectId);
      for (final (i, speaker) in turns.indexed) {
        await segments.create(
          projectId: projectId,
          characterId: cast[speaker].id,
          content: 'Line ${i + 1}',
        );
      }
      return cast;
    });
    await pumpApp(
      tester,
      databaseOverrides: [
        appDatabaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
      ],
    );
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go(AppRoutes.editor(projectId));
    await settle(tester);
    return cast;
  }

  // Avatar cũng có chữ cái đầu nên tìm theo nhãn chip, không theo chữ.
  Finder chip(String name) => find.byWidgetPredicate(
    (w) => w is ActionChip && (w.label as Text).data == name,
  );
  final addButton = find.byTooltip('Thêm nhân vật');
  Finder inDialog(String text) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> choose(WidgetTester tester, String name, String action) async {
    await tap(tester, chip(name));
    await tap(
      tester,
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(action),
      ),
    );
  }

  /// Tên nhân vật và chữ của từng bong bóng, từ trên xuống.
  List<(String, String)> bubbles(WidgetTester tester) => [
    for (final b in tester.widgetList<DialogueBubble>(
      find.byType(DialogueBubble),
    ))
      (b.characterName, b.text),
  ];

  Color avatarIn(WidgetTester tester, Finder parent) => tester
      .widget<CircleAvatar>(
        find.descendant(of: parent, matching: find.byType(CircleAvatar)),
      )
      .backgroundColor!;

  List<String> chipNames(WidgetTester tester) => [
    for (final c in tester.widgetList<ActionChip>(
      find.descendant(
        of: find.byType(CharacterStrip),
        matching: find.byType(ActionChip),
      ),
    ))
      if (c.tooltip == null) (c.label as Text).data!,
  ];

  testWidgets('hội thoại mới có A, B; thêm tới 4 thì nút + biến mất, xoá bớt '
      'thì hiện lại', (tester) async {
    await openDialogue(tester);
    expect(chipNames(tester), ['A', 'B']);
    await tap(tester, addButton);
    await tap(tester, addButton);
    expect(chipNames(tester), ['A', 'B', 'C', 'D']);
    expect(addButton, findsNothing);

    await choose(tester, 'C', 'Xoá');
    expect(inDialog('C chưa có lượt thoại nào.'), findsOneWidget);
    await tap(tester, inDialog('Xoá'));
    expect(chipNames(tester), ['A', 'B', 'D']);
    expect(addButton, findsOneWidget);
  });

  testWidgets('bấm + hai lần liền khi còn một chỗ: đủ 4, không báo lỗi', (
    tester,
  ) async {
    await openDialogue(tester, names: ['A', 'B', 'C']);
    await tester.tap(addButton);
    await tester.tap(addButton);
    await settle(tester);
    expect(chipNames(tester), ['A', 'B', 'C', 'D']);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('còn 2 nhân vật thì không xoá được', (tester) async {
    await openDialogue(tester);
    await choose(tester, 'A', 'Xoá');
    expect(find.text('Hội thoại cần ít nhất 2 nhân vật'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      await runDb(tester, () => characters.getByProject(projectId)),
      hasLength(2),
    );
  });

  testWidgets('đổi tên thì chip và mọi lượt thoại đổi theo', (tester) async {
    await openDialogue(tester, turns: [0, 1, 0]);
    await choose(tester, 'A', 'Đổi tên');
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(EditableText),
      ),
      ' Receptionist ',
    );
    await settle(tester);
    await tap(tester, inDialog('Lưu'));
    expect(chipNames(tester), ['Receptionist', 'B']);
    expect(bubbles(tester), [
      ('Receptionist', 'Line 1'),
      ('B', 'Line 2'),
      ('Receptionist', 'Line 3'),
    ]);
  });

  testWidgets('tên trống, trùng hoặc quá 30 ký tự thì báo và không lưu được', (
    tester,
  ) async {
    await openDialogue(tester, names: ['A', 'Guest']);
    await choose(tester, 'A', 'Đổi tên');
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(EditableText),
    );
    AppButton save() => tester.widget<AppButton>(
      find.ancestor(of: inDialog('Lưu'), matching: find.byType(AppButton)),
    );
    for (final (name, error) in [
      ('  ', 'Tên không được để trống'),
      ('gUEST', 'Đã có nhân vật tên này'),
      ('x' * 31, 'Tên dài tối đa 30 ký tự'),
    ]) {
      await tester.enterText(field, name);
      await settle(tester);
      expect(inDialog(error), findsOneWidget);
      expect(save().onPressed, isNull);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget, reason: name);
    }

    await tester.enterText(field, 'x' * 30);
    await settle(tester);
    expect(inDialog('30/30 ký tự'), findsOneWidget);
    await tester.showKeyboard(field);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(chipNames(tester), ['x' * 30, 'Guest']);
  });

  testWidgets('bấm giữ chip đang có 3 lượt rồi xoá: chuyển lượt cho người được '
      'chọn', (tester) async {
    // Đủ cao để thấy cả năm lượt phía trên thanh soạn.
    setScreen(tester, const Size(800, 1000));
    await openDialogue(
      tester,
      names: ['A', 'B', 'C', 'D'],
      turns: [2, 0, 2, 1, 2],
    );
    await tester.ensureVisible(chip('C'));
    await tester.longPress(chip('C'));
    await settle(tester);
    await tap(tester, find.text('Xoá'));

    expect(inDialog('Xoá nhân vật C?'), findsOneWidget);
    expect(
      inDialog('C đang có 3 lượt thoại. Chuyển các lượt này cho:'),
      findsOneWidget,
    );
    final options = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byWidgetPredicate((w) => w is RadioListTile),
    );
    expect(options, findsNWidgets(4));
    for (final option in ['A', 'B', 'D', 'Xoá luôn 3 lượt']) {
      expect(inDialog(option), findsOneWidget);
    }

    // Huỷ thì không đổi gì.
    await tap(tester, inDialog('Huỷ'));
    expect(chipNames(tester), ['A', 'B', 'C', 'D']);

    await choose(tester, 'C', 'Xoá');
    await tap(tester, inDialog('D'));
    await tap(tester, inDialog('Xoá'));
    expect(chipNames(tester), ['A', 'B', 'D']);
    expect(bubbles(tester), [
      ('D', 'Line 1'),
      ('A', 'Line 2'),
      ('D', 'Line 3'),
      ('B', 'Line 4'),
      ('D', 'Line 5'),
    ]);
  });

  testWidgets('chọn xoá luôn thì chỉ lượt của nhân vật đó mất', (tester) async {
    await openDialogue(tester, names: ['A', 'B', 'C'], turns: [2, 0, 2]);
    await choose(tester, 'C', 'Xoá');
    await tap(tester, inDialog('Xoá luôn 2 lượt'));
    await tap(tester, inDialog('Xoá'));
    expect(chipNames(tester), ['A', 'B']);
    expect(bubbles(tester), [('A', 'Line 2')]);
  });

  testWidgets('không ghi được thì báo, nhân vật và lượt thoại còn nguyên', (
    tester,
  ) async {
    await openDialogue(tester, names: ['A', 'B', 'C'], turns: [2]);
    await runDb(
      tester,
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE UPDATE ON projects '
        "BEGIN SELECT RAISE(ABORT, 'x'); END",
      ),
    );
    await choose(tester, 'C', 'Xoá');
    await tap(tester, inDialog('Xoá'));
    expect(find.text('Chưa lưu được thay đổi, hãy thử lại'), findsOneWidget);
    expect(chipNames(tester), ['A', 'B', 'C']);
    expect(bubbles(tester), [('C', 'Line 1')]);
  });

  testWidgets('chip và bong bóng cùng màu, xoá nhân vật khác không đổi màu', (
    tester,
  ) async {
    await openDialogue(tester, names: ['A', 'B', 'C'], turns: [0, 1, 2]);
    Finder bubble(String name) => find.byWidgetPredicate(
      (w) => w is DialogueBubble && w.characterName == name,
    );
    final colors = CharacterColors.light.colors;
    void expectColor(String name, int index) {
      expect(avatarIn(tester, chip(name)), colors[index].background);
      expect(avatarIn(tester, bubble(name)), colors[index].background);
    }

    expectColor('A', 0);
    expectColor('B', 1);
    expectColor('C', 2);

    await choose(tester, 'A', 'Xoá');
    await tap(tester, inDialog('Xoá luôn 1 lượt'));
    await tap(tester, inDialog('Xoá'));
    expect(chipNames(tester), ['B', 'C']);
    expectColor('B', 1);
    expectColor('C', 2);
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn 320 dp, chữ gấp đôi, tên 30 ký tự, nền '
        '${brightness.name}: không tràn', (tester) async {
      setScreen(tester, const Size(320, 640), textScale: 2);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final long = 'Người quản lý khách sạn số một';
      expect(long.length, 30);
      await openDialogue(tester, names: [long, 'B', 'C'], turns: [0, 1, 2]);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      await tap(tester, chip(long));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tap(tester, find.text('Đổi tên'));
      await tap(tester, inDialog('Huỷ'));
      await choose(tester, long, 'Xoá');
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(tester.takeException(), isNull);
    });
  }
}
