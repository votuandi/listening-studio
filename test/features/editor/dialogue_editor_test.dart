import 'dart:async';
import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/dialogue.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/features/editor/dialogue_composer.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late CharacterRepository characters;
  late int projectId;
  late List<Character> cast;

  setUp(() {
    db = openTestDatabase();
    segments = SegmentRepository(db);
    characters = CharacterRepository(db);
    addTearDown(db.close);
  });

  final line = find.descendant(
    of: find.byType(DialogueComposer),
    matching: find.byType(EditableText),
  );
  final add = find.byTooltip('Thêm lượt thoại');
  final done = find.byTooltip('Sửa xong');
  Finder bubble(String text) =>
      find.byWidgetPredicate((w) => w is DialogueBubble && w.text == text);

  /// Chữ trong bong bóng; tâm của [bubble] có thể nằm ngoài khung chữ.
  Finder words(String text) =>
      find.descendant(of: bubble(text), matching: find.text(text));
  Finder handle(String text) => find.descendant(
    of: find.ancestor(of: bubble(text), matching: find.byType(Dismissible)),
    matching: find.byIcon(Icons.reorder),
  );

  /// Tạo hội thoại [names] với [lines]; người nói lần lượt theo vòng.
  Future<void> create(
    WidgetTester tester, {
    List<String> names = const ['Receptionist', 'Guest'],
    List<String> lines = const [],
  }) => runDb(tester, () async {
    final project = await ProjectRepository(db).create(
      title: 'Hotel',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    projectId = project.id;
    cast = [
      for (final name in names)
        await characters.create(projectId: projectId, name: name),
    ];
    for (final (i, text) in lines.indexed) {
      await segments.create(
        projectId: projectId,
        characterId: cast[i % cast.length].id,
        content: text,
      );
    }
  });

  /// Mở app (lần nữa) ở màn soạn của bài.
  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
    double textScale = 1,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(projectId)),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> say(WidgetTester tester, String text) async {
    await tester.enterText(line, text);
    await tester.pump();
    await tap(tester, add);
  }

  Future<void> swipe(WidgetTester tester, String text) async {
    await tester.fling(words(text), const Offset(-500, 0), 2000);
    await settle(tester);
  }

  /// Kéo tay cầm của [text] đi [dy].
  Future<void> drag(WidgetTester tester, String text, double dy) async {
    final gesture = await tester.startGesture(tester.getCenter(handle(text)));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, dy / 10));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await gesture.up();
    await settle(tester);
  }

  /// (tên, chữ, số thứ tự, bên phải) của từng bong bóng đang hiện.
  List<(String, String, int, bool)> shown(WidgetTester tester) => [
    for (final b in tester.widgetList<DialogueBubble>(
      find.byType(DialogueBubble),
    ))
      (b.characterName, b.text, b.number, b.alignRight),
  ];
  List<String> texts(WidgetTester tester) => [
    for (final (_, text, _, _) in shown(tester)) text,
  ];

  Future<List<String>> saved(WidgetTester tester) => runDb(
    tester,
    () async => [
      for (final s in await segments.getByProject(projectId)) s.content,
    ],
  );
  Future<TurnDraft> savedDraft(WidgetTester tester) =>
      runDb(tester, () => segments.readDraft(projectId));

  String typed(WidgetTester tester) =>
      tester.widget<EditableText>(line).controller.text;
  String speaker(WidgetTester tester) => tester
      .widget<DialogueComposer>(find.byType(DialogueComposer))
      .speaker
      .name;

  Future<void> breakSaving(WidgetTester tester) => runDb(
    tester,
    () => db.customStatement(
      'CREATE TRIGGER full BEFORE UPDATE ON projects '
      "BEGIN SELECT RAISE(ABORT, 'x'); END",
    ),
  );
  Future<void> repairSaving(WidgetTester tester) =>
      runDb(tester, () => db.customStatement('DROP TRIGGER full'));

  testWidgets('hội thoại trống; thêm lượt: trái rồi phải, ô nhập trống lại, '
      'sang người kế tiếp, bàn phím vẫn mở', (tester) async {
    await create(tester);
    await open(tester);
    expect(find.textContaining('Chưa có lượt thoại nào'), findsOneWidget);
    expect(find.text('Lượt tiếp theo:'), findsOneWidget);
    expect(speaker(tester), 'Receptionist');

    await tester.showKeyboard(line);
    await say(tester, '  Good morning, how can I help you? ');
    expect(typed(tester), '');
    expect(speaker(tester), 'Guest');
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.widget<EditableText>(line).focusNode.hasFocus, isTrue);

    await say(tester, "I'd like to book a room for two nights.");
    expect(speaker(tester), 'Receptionist');
    expect(shown(tester), [
      ('Receptionist', 'Good morning, how can I help you?', 1, false),
      ('Guest', "I'd like to book a room for two nights.", 2, true),
    ]);
    expect(await saved(tester), texts(tester));
  });

  testWidgets('Enter của bàn phím ngoài và nút gửi của bàn phím ảo đều thêm '
      'lượt, vẫn giữ ô nhập', (tester) async {
    await create(tester);
    await open(tester);
    await tester.enterText(line, 'One.');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    await tester.enterText(line, 'Two.');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await settle(tester);
    expect(await saved(tester), ['One.', 'Two.']);
    expect(typed(tester), '');
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('lượt rỗng không thêm được', (tester) async {
    await create(tester);
    await open(tester);
    for (final text in ['', '  \n ']) {
      await tester.enterText(line, text);
      await tester.pump();
      await tester.tap(add);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await settle(tester);
    }
    expect(await saved(tester), isEmpty);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('dán nhiều dòng thì thành một lượt, giữ chỗ xuống dòng', (
    tester,
  ) async {
    await create(tester);
    await open(tester);
    await say(tester, 'Yes.\nOf course.\n\n');
    expect(await saved(tester), ['Yes.\nOf course.']);
  });

  testWidgets('thêm hai lượt liền không chờ ghi: đủ cả hai, đúng người', (
    tester,
  ) async {
    await create(tester);
    await open(tester);
    for (final text in ['One.', 'Two.', 'Three.']) {
      await tester.enterText(line, text);
      await tester.pump();
      await tester.tap(add);
      await tester.pump();
    }
    await settle(tester);
    expect(shown(tester).map((b) => (b.$1, b.$2)), [
      ('Receptionist', 'One.'),
      ('Guest', 'Two.'),
      ('Receptionist', 'Three.'),
    ]);
  });

  testWidgets('chọn người nói khác cho lượt kế tiếp, sau đó lại theo vòng', (
    tester,
  ) async {
    await create(tester, names: ['A1', 'B1', 'C1'], lines: ['One.']);
    await open(tester);
    expect(speaker(tester), 'B1');
    await tester.showKeyboard(line);
    await tap(tester, find.widgetWithText(TextButton, 'B1'));
    await tap(tester, find.widgetWithText(MenuItemButton, 'C1'));
    expect(speaker(tester), 'C1');
    expect(tester.testTextInput.isVisible, isTrue);
    await say(tester, 'Two.');
    expect(shown(tester).last, ('C1', 'Two.', 2, false));
    expect(speaker(tester), 'A1');
  });

  testWidgets('kéo tay cầm đổi thứ tự: số cập nhật, lưu ngay', (tester) async {
    await create(tester, lines: ['One.', 'Two.', 'Three.']);
    await open(tester);
    await drag(tester, 'Two.', -120);
    expect(shown(tester), [
      ('Guest', 'Two.', 1, true),
      ('Receptionist', 'One.', 2, false),
      ('Receptionist', 'Three.', 3, false),
    ]);
    expect(await saved(tester), ['Two.', 'One.', 'Three.']);

    await drag(tester, 'Two.', 400);
    expect(await saved(tester), ['One.', 'Three.', 'Two.']);
    expect(texts(tester), ['One.', 'Three.', 'Two.']);
    // Người kế tiếp tính theo lượt đang ở cuối.
    expect(speaker(tester), 'Receptionist');
  });

  testWidgets('vuốt trái thì xoá, Hoàn tác trong 5 giây trả về đúng chỗ', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.', 'Three.']);
    await open(tester);
    await swipe(tester, 'One.');
    expect(texts(tester), ['Two.', 'Three.']);
    expect(await saved(tester), ['Two.', 'Three.']);
    expect(find.text('Đã xoá'), findsOneWidget);
    // Thông báo không che ô nhập.
    expect(
      tester.getBottomLeft(find.byType(SnackBar)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(DialogueComposer)).dy),
    );
    await tap(tester, find.text('Hoàn tác'));
    expect(texts(tester), ['One.', 'Two.', 'Three.']);
    expect(await saved(tester), ['One.', 'Two.', 'Three.']);
  });

  testWidgets('thông báo xoá hiện 5 giây rồi tắt; vuốt phải không xoá', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await tester.fling(words('One.'), const Offset(500, 0), 2000);
    await settle(tester);
    expect(texts(tester), ['One.', 'Two.']);

    await tester.fling(words('One.'), const Offset(-500, 0), 2000);
    var visible = Duration.zero;
    const step = Duration(milliseconds: 50);
    for (var i = 0; i < 200; i++) {
      await tester.pump(step);
      if (find.text('Đã xoá').evaluate().isNotEmpty) visible += step;
    }
    // Cộng thêm hoạt ảnh hiện và ẩn.
    expect(visible.inMilliseconds, inInclusiveRange(5000, 5700));
  });

  testWidgets('xoá, thêm và đổi chỗ liền nhau khi chưa ghi xong', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.', 'Three.']);
    await open(tester);
    await tester.enterText(line, 'Four.');
    await tester.pump();
    await tester.tap(add);
    await swipe(tester, 'Two.');
    await drag(tester, 'Three.', -120);
    await tap(tester, find.text('Hoàn tác'));
    expect(await saved(tester), ['Three.', 'Two.', 'One.', 'Four.']);
    expect(texts(tester), await saved(tester));
  });

  testWidgets('chạm lượt để sửa: tự lưu, đổi người nói, lượt đang gõ dở còn '
      'nguyên', (tester) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await tester.enterText(line, 'Draft');
    await tap(tester, words('One.'));
    expect(find.text('Sửa lượt 1:'), findsOneWidget);
    expect(typed(tester), 'One.');
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(line, 'One more.');
    await tester.pump();
    expect(find.text('Đang lưu…'), findsOneWidget);
    await settle(tester);
    expect(find.text('Đã tự lưu'), findsOneWidget);
    expect(await saved(tester), ['One more.', 'Two.']);

    await tap(tester, find.widgetWithText(TextButton, 'Receptionist'));
    await tap(tester, find.widgetWithText(MenuItemButton, 'Guest'));
    expect(shown(tester).first, ('Guest', 'One more.', 1, true));
    expect(await saved(tester), ['One more.', 'Two.']);

    await tester.enterText(line, 'One more time.');
    await tap(tester, done);
    expect(texts(tester), ['One more time.', 'Two.']);
    expect(await saved(tester), ['One more time.', 'Two.']);
    expect(find.text('Lượt tiếp theo:'), findsOneWidget);
    expect(typed(tester), 'Draft');
  });

  testWidgets('đang sửa mà chạm lượt khác thì lưu lượt trước rồi mới chuyển', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await tap(tester, words('One.'));
    await tester.enterText(line, 'First.');
    await tap(tester, words('Two.'));
    expect(typed(tester), 'Two.');
    expect(await saved(tester), ['First.', 'Two.']);
  });

  testWidgets('xoá trống lượt đang sửa: báo, không lưu lượt rỗng', (
    tester,
  ) async {
    await create(tester, lines: ['One.']);
    await open(tester);
    await tap(tester, words('One.'));
    await tester.enterText(line, ' ');
    await settle(tester);
    expect(find.text('Lời thoại không được để trống'), findsOneWidget);
    await tap(tester, done);
    expect(find.text('Sửa lượt 1:'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(await saved(tester), ['One.']);
  });

  testWidgets('xoá lượt đang sửa rồi hoàn tác: có cả chữ vừa gõ', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await tap(tester, words('One.'));
    await tester.enterText(line, 'One, edited.');
    await swipe(tester, 'One.');
    expect(find.text('Lượt tiếp theo:'), findsOneWidget);
    expect(await saved(tester), ['Two.']);
    await tap(tester, find.text('Hoàn tác'));
    expect(await saved(tester), ['One, edited.', 'Two.']);
    expect(find.text('Đã tự lưu'), findsOneWidget);
  });

  testWidgets('xoá nhân vật khi đang sửa lượt của người đó và đang chọn người '
      'đó cho lượt mới', (tester) async {
    await create(
      tester,
      names: ['Ann', 'Bob', 'Cat'],
      lines: ['1.', '2.', '3.'],
    );
    await open(tester);
    await tap(tester, find.widgetWithText(TextButton, 'Ann'));
    await tap(tester, find.widgetWithText(MenuItemButton, 'Cat'));
    await tester.enterText(line, 'Draft');
    await settle(tester);
    await tap(tester, words('3.'));
    await tester.enterText(line, 'Three.');
    await tester.pump();

    await tap(tester, find.widgetWithText(ActionChip, 'Cat'));
    await tap(tester, find.text('Xoá'));
    await tap(tester, find.text('Xoá luôn 1 lượt'));
    await tap(tester, find.widgetWithText(AppButton, 'Xoá'));
    expect(texts(tester), ['1.', '2.']);
    expect(find.text('Lượt tiếp theo:'), findsOneWidget);
    expect(typed(tester), 'Draft');
    expect(speaker(tester), 'Ann');
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Đã tự lưu'), findsOneWidget);
    await tap(tester, add);
    expect(await saved(tester), ['1.', '2.', 'Draft']);
  });

  testWidgets('rời màn khi đang gõ dở: mở lại thấy đủ chữ và người đã chọn', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await tap(tester, find.widgetWithText(TextButton, 'Receptionist'));
    await tap(tester, find.widgetWithText(MenuItemButton, 'Guest'));
    await tester.enterText(line, 'And one mo');
    await tester.pump();
    await tap(tester, find.byType(BackButton));
    expect(find.text('Thư viện bài nghe'), findsOneWidget);

    await open(tester);
    expect(typed(tester), 'And one mo');
    expect(speaker(tester), 'Guest');
    expect(texts(tester), ['One.', 'Two.']);
  });

  testWidgets('app rời tiền cảnh khi đang gõ dở và khi đang sửa thì lưu luôn', (
    tester,
  ) async {
    await create(tester, lines: ['One.']);
    await open(tester);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await tester.enterText(line, 'Draft');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect((await savedDraft(tester)).text, 'Draft');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await tap(tester, words('One.'));
    await tester.enterText(line, 'One, edited.');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(await saved(tester), ['One, edited.']);
  });

  testWidgets('không thêm được thì báo, chữ và người nói quay lại ô nhập; rời '
      'màn thì hỏi', (tester) async {
    await create(tester, lines: ['One.']);
    await open(tester);
    await breakSaving(tester);
    await say(tester, 'Two.');
    expect(find.text('Chưa lưu được lượt thoại, hãy thử lại'), findsOneWidget);
    expect(typed(tester), 'Two.');
    expect(speaker(tester), 'Guest');
    expect(texts(tester), ['One.']);
    await tap(tester, find.byType(BackButton));
    expect(find.byType(AlertDialog), findsOneWidget);

    await repairSaving(tester);
    await tap(tester, find.widgetWithText(AppButton, 'Thử lại'));
    expect(find.text('Thư viện bài nghe'), findsOneWidget);
    expect((await savedDraft(tester)).text, 'Two.');
  });

  testWidgets('không xoá, không đổi chỗ được thì báo và trả lại như cũ', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await breakSaving(tester);
    await swipe(tester, 'One.');
    expect(find.text('Chưa lưu được lượt thoại, hãy thử lại'), findsOneWidget);
    expect(texts(tester), ['One.', 'Two.']);
    await drag(tester, 'Two.', -120);
    expect(texts(tester), ['One.', 'Two.']);
  });

  testWidgets('hoàn tác sau khi đã rời màn vẫn lấy lại được lượt', (
    tester,
  ) async {
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    await swipe(tester, 'One.');
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Hoàn tác'));
    expect(await saved(tester), ['One.', 'Two.']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('thời lượng từng lượt và thanh thông tin', (tester) async {
    final twenty = List.filled(20, 'word').join(' ');
    await create(tester, lines: [twenty, 'Hi.']);
    await open(tester);
    Finder inBubble(String text, String label) =>
        find.descendant(of: bubble(text), matching: find.text(label));
    expect(inBubble(twenty, '~0:08'), findsOneWidget);
    expect(inBubble(twenty, 'Receptionist'), findsOneWidget);
    expect(inBubble('Hi.', '~0:01'), findsOneWidget);
    expect(find.text('2 lượt'), findsOneWidget);
    expect(find.text('21 từ'), findsOneWidget);
    await say(tester, twenty);
    expect(find.text('3 lượt'), findsOneWidget);
    expect(find.text('41 từ'), findsOneWidget);
    // Hai lần nghỉ giữa lượt, mỗi lần 0,8 giây.
    expect(find.text('~0:18'), findsOneWidget);
  });

  testWidgets('nút Tạo âm thanh tắt khi chưa có lượt nào và khi quá 5.000 từ', (
    tester,
  ) async {
    final create_ = find.widgetWithText(AppButton, 'Tạo âm thanh');
    bool enabled() => tester.widget<AppButton>(create_).onPressed != null;
    await create(tester);
    await open(tester);
    expect(enabled(), isFalse);
    await say(tester, 'Hi.');
    expect(enabled(), isTrue);
    await runDb(
      tester,
      () => segments.create(
        projectId: projectId,
        characterId: cast.first.id,
        content: List.filled(5000, 'word').join(' '),
      ),
    );
    await settle(tester);
    expect(enabled(), isFalse);
    expect(find.textContaining('Hãy bớt 1 từ'), findsOneWidget);
  });

  testWidgets('300 lượt: chỉ dựng lượt đang thấy, gõ chữ không dựng lại bong '
      'bóng, thêm lượt thì cuộn tới cuối', (tester) async {
    final random = Random(18);
    await create(
      tester,
      lines: [
        for (var i = 1; i <= 300; i++)
          'Line $i. ${'word ' * random.nextInt(40)}'.trim(),
      ],
    );
    await open(tester, size: const Size(390, 844));
    expect(find.text('300 lượt'), findsOneWidget);
    final built = find.byType(DialogueBubble, skipOffstage: false);
    expect(built.evaluate().length, lessThan(20));

    final before = tester.widgetList(built).toList();
    await tester.enterText(line, 'H');
    await tester.enterText(line, 'He');
    await tester.pump();
    // Lần gõ đầu đổi trạng thái lưu, các lần sau thì không.
    final afterFirst = tester.widgetList(built).toList();
    await tester.enterText(line, 'Hel');
    await tester.pump();
    expect(tester.widgetList(built).toList(), afterFirst);
    expect(before.length, afterFirst.length);

    await say(tester, 'The last line.');
    expect(words('The last line.').hitTestable(), findsOneWidget);
    expect(shown(tester).last.$3, 301);
    expect(built.evaluate().length, lessThan(20));
  });

  testWidgets('bàn phím mở không che lượt đang sửa và ô nhập', (tester) async {
    await create(tester, lines: [for (var i = 1; i <= 8; i++) 'Line $i.']);
    await open(tester, size: const Size(390, 844));
    final target = texts(tester)
        .lastWhere((text) => words(text).hitTestable().evaluate().isNotEmpty);
    await tester.tap(words(target));
    await settle(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await settle(tester);
    final composer = tester.getRect(find.byType(DialogueComposer));
    expect(tester.getRect(line).bottom, lessThan(844 - 336));
    expect(tester.getRect(bubble(target)).bottom, lessThan(composer.top + 60));
    expect(words(target).hitTestable(), findsOneWidget);
    expect(line.hitTestable(), findsOneWidget);
  });

  testWidgets('trình đọc màn hình: có tên hành động xoá, tay cầm và ô nhập', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await create(tester, lines: ['One.', 'Two.']);
    await open(tester);
    final node = tester.getSemantics(bubble('One.'));
    final labels = [
      for (final id in node.getSemanticsData().customSemanticsActionIds!)
        CustomSemanticsAction.getAction(id)!.label,
    ];
    expect(labels, contains('Xoá lượt'));
    expect(find.bySemanticsLabel('Kéo để đổi thứ tự lượt 1'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Lời thoại')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('đọc lượt thoại bị lỗi thì báo, không có thanh soạn', (
    tester,
  ) async {
    await create(tester);
    await runDb(
      tester,
      () => db.customStatement('ALTER TABLE segments RENAME TO broken'),
    );
    await open(tester);
    expect(find.text('Không mở được bài nghe'), findsOneWidget);
    expect(find.byType(DialogueComposer), findsNothing);
    await runDb(
      tester,
      () => db.customStatement('ALTER TABLE broken RENAME TO segments'),
    );
    await tap(tester, find.text('Thử lại'));
    expect(find.byType(DialogueComposer), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn 320 dp, chữ gấp đôi, có bàn phím, nền ${brightness.name}: '
        'không tràn, đủ tương phản và vùng chạm', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final long = 'Người quản lý khách sạn số một';
      await create(
        tester,
        names: [long, 'Guest'],
        lines: ['Hello there. ' * 6, 'Bye.'],
      );
      await open(tester, size: const Size(320, 640), textScale: 2);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tap(tester, find.widgetWithText(TextButton, long));
      expect(tester.takeException(), isNull);
      await tap(tester, find.widgetWithText(MenuItemButton, 'Guest'));
      await tester.enterText(line, 'Many words here. ' * 10);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
