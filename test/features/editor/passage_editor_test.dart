import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _twoParagraphs =
    'My name is Tom. I live near York. I get up at 6 a.m. every day.\n\n'
    'We have twelve cows. Is it far? No, it is close.';

void main() {
  late AppDatabase db;
  late SegmentRepository segments;

  setUp(() {
    db = openTestDatabase();
    segments = SegmentRepository(db);
    addTearDown(db.close);
  });

  final body = find.byType(EditableText).last;
  final create = find.widgetWithText(AppButton, 'Tạo âm thanh');

  Future<int> add(WidgetTester tester, [String text = '']) async {
    final project = await runDb(
      tester,
      () => ProjectRepository(db).create(
        title: 'Farm',
        type: ProjectType.passage,
        accent: ProjectAccent.us,
      ),
    );
    await runDb(tester, () => segments.savePassage(project.id, text));
    return project.id;
  }

  Future<String> saved(WidgetTester tester, int id) =>
      runDb(tester, () => segments.readPassage(id));

  /// Mở app rồi chạm vào thẻ, như giáo viên mở lại bài.
  Future<void> open(WidgetTester tester) async {
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await settle(tester);
    await tester.tap(find.text('Farm'));
    await settle(tester);
  }

  String text(WidgetTester tester) =>
      tester.widget<EditableText>(body).controller.text;

  Future<void> breakSaving(WidgetTester tester) => runDb(
    tester,
    () => db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON segments '
      "BEGIN SELECT RAISE(ABORT, 'x'); END",
    ),
  );

  Future<void> repairSaving(WidgetTester tester) =>
      runDb(tester, () => db.customStatement('DROP TRIGGER full'));

  testWidgets('bài mới: con trỏ ở khung soạn, bàn phím bật', (tester) async {
    final id = await add(tester);
    await open(tester);
    expect(tester.testTextInput.isVisible, isFalse);
    GoRouter.of(tester.element(body)).go(AppRoutes.library);
    await settle(tester);
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go(AppRoutes.editor(id, isNew: true));
    await settle(tester);
    expect(tester.widget<EditableText>(body).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('số liệu đổi ngay theo từng lần gõ', (tester) async {
    await add(tester);
    await open(tester);
    expect(find.text('0 đoạn · 0 câu'), findsOneWidget);

    final sentence = '${List.filled(14, 'word').join(' ')}.';
    final paragraph = List.filled(3, sentence).join(' ');
    await tester.enterText(body, '$paragraph\n\n$paragraph');
    await tester.pump();
    expect(find.text('2 đoạn · 6 câu'), findsOneWidget);
    expect(find.text('84 từ'), findsOneWidget);
    expect(find.text('~0:36'), findsOneWidget);

    await tester.enterText(body, '$paragraph\n\n$paragraph Bye');
    await tester.pump();
    expect(find.text('2 đoạn · 7 câu'), findsOneWidget);
    expect(find.text('85 từ'), findsOneWidget);
    expect(find.text('~0:36'), findsOneWidget);
  });

  testWidgets('tự lưu sau 1 giây ngừng gõ, giữ nguyên bản gốc', (tester) async {
    final id = await add(tester);
    await open(tester);
    const typed = '\n  “Hi”  there…\n\n\n Tom  \n';
    await tester.enterText(body, typed);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Đang lưu…'), findsOneWidget);
    expect(await saved(tester, id), '');
    await settle(tester);
    expect(find.text('Đã tự lưu'), findsOneWidget);
    expect(await saved(tester, id), typed);

    // Bị tắt hẳn rồi mở lại.
    await open(tester);
    expect(text(tester), typed);
  });

  testWidgets('app vào nền ngay sau khi gõ thì lưu luôn', (tester) async {
    final id = await add(tester);
    await open(tester);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await tester.enterText(body, 'Hello.');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    for (var i = 0; i < 20; i++) {
      await tester.pump();
    }
    expect(await saved(tester, id), 'Hello.');
  });

  for (final (name, back) in [
    ('nút quay lại', (WidgetTester t) => t.tap(find.byType(BackButton))),
    ('nút Back của máy', (WidgetTester t) => t.binding.handlePopRoute()),
  ]) {
    testWidgets('$name ngay sau khi gõ: lưu xong mới rời, mở lại thấy đủ chữ', (
      tester,
    ) async {
      final id = await add(tester, 'Old.');
      await open(tester);
      await tester.enterText(body, 'New text.');
      await tester.pump();
      await back(tester);
      // Mở lại ngay khi thẻ vừa hiện, màn cũ còn đang trượt ra.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(await saved(tester, id), 'New text.');
      await tester.tap(find.text('Đoạn văn · 2 từ · ~0:00'));
      await settle(tester);
      expect(text(tester), 'New text.');
    });
  }

  testWidgets('bị gỡ khỏi màn hình khi chưa kịp lưu vẫn ghi nốt', (
    tester,
  ) async {
    final id = await add(tester);
    await open(tester);
    await tester.enterText(body, 'Hello.');
    GoRouter.of(tester.element(body)).go(AppRoutes.library);
    await settle(tester);
    expect(await saved(tester, id), 'Hello.');
  });

  testWidgets('không ghi được: báo, tự thử lại, giữ chữ trên màn hình', (
    tester,
  ) async {
    final id = await add(tester);
    await open(tester);
    await breakSaving(tester);
    await tester.enterText(body, 'Hello.');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('Chưa lưu được nội dung'), findsOneWidget);
    expect(text(tester), 'Hello.');

    await repairSaving(tester);
    await tester.tap(find.byTooltip('Thử lại'));
    await settle(tester);
    expect(find.text('Đã tự lưu'), findsOneWidget);
    expect(await saved(tester, id), 'Hello.');
  });

  testWidgets('không ghi được mà rời màn thì hỏi trước', (tester) async {
    final id = await add(tester);
    await open(tester);
    await breakSaving(tester);
    await tester.enterText(body, 'Hello.');
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);

    // Đóng hộp thoại là ở lại.
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(text(tester), 'Hello.');

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await repairSaving(tester);
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.byType(BackButton), findsNothing);
    expect(await saved(tester, id), 'Hello.');
  });

  testWidgets('chọn vẫn rời đi khi không ghi được thì về Thư viện', (
    tester,
  ) async {
    await add(tester);
    await open(tester);
    await breakSaving(tester);
    await tester.enterText(body, 'Hello.');
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text('Vẫn rời đi'));
    await settle(tester);
    expect(find.text('Thư viện bài nghe'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('hoàn tác, làm lại bằng nút và phím tắt, kết quả được lưu', (
    tester,
  ) async {
    final id = await add(tester, 'One.');
    await open(tester);
    IconButton button(IconData icon) =>
        tester.widget(find.widgetWithIcon(IconButton, icon));
    expect(button(Icons.undo).onPressed, isNull);
    expect(button(Icons.redo).onPressed, isNull);

    await tester.enterText(body, 'One. Two.');
    await tester.pump();
    // Hoàn tác ngay, chưa tới nửa giây sau khi gõ.
    await tester.tap(find.byTooltip('Hoàn tác'));
    await tester.pump();
    expect(text(tester), 'One.');
    expect(button(Icons.undo).onPressed, isNull);
    await tester.tap(find.byTooltip('Làm lại'));
    await tester.pump();
    expect(text(tester), 'One. Two.');
    await settle(tester);
    await settle(tester);
    expect(await saved(tester, id), 'One. Two.');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(text(tester), 'One.');
    expect(find.text('1 từ'), findsOneWidget);
    await settle(tester);
    await settle(tester);
    expect(await saved(tester, id), 'One.');
  });

  testWidgets('xem trước: câu đánh số liên tục, nhóm theo đoạn', (
    tester,
  ) async {
    await add(tester, _twoParagraphs);
    await open(tester);
    await tester.tap(find.byTooltip('Lựa chọn khác'));
    await settle(tester);
    await tester.tap(find.text('Xem trước dạng câu'));
    await settle(tester);

    final rows = [
      for (final t in tester.widgetList<Text>(
        find.descendant(of: find.byType(ListView), matching: find.byType(Text)),
      ))
        t.data ?? t.textSpan!.toPlainText(),
    ];
    expect(rows, [
      'Đoạn 1',
      '1', 'My name is Tom.', //
      '2', 'I live near York.',
      '3', 'I get up at 6 a.m. every day.',
      'Đọc là: I get up at six a.m. every day.',
      'Đoạn 2',
      '4', 'We have twelve cows.',
      '5', 'Is it far?',
      '6', 'No, it is close.',
    ]);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(text(tester), _twoParagraphs);
  });

  testWidgets('nút Tạo âm thanh tắt khi trống, chạm vào thì giải thích', (
    tester,
  ) async {
    await add(tester, ' \n\n ');
    await open(tester);
    expect(tester.widget<AppButton>(create).onPressed, isNull);
    await tester.tap(create);
    await settle(tester);
    expect(
      find.text('Hãy nhập nội dung trước khi tạo âm thanh'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));

    await tester.enterText(body, 'Hello.');
    await tester.pump();
    expect(tester.widget<AppButton>(create).onPressed, isNotNull);
    await tester.tap(create);
    await settle(tester);
    expect(
      find.textContaining('Gói giọng đọc chưa có trên máy'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('quá 5.000 từ: cảnh báo, chặn nút nhưng vẫn lưu đủ', (
    tester,
  ) async {
    final id = await add(tester);
    await open(tester);
    final full = 'word ' * 5000;
    await tester.enterText(body, full);
    await settle(tester);
    await settleUntil(tester, find.text('5.000 từ'));
    expect(tester.widget<AppButton>(create).onPressed, isNotNull);
    expect(find.textContaining('tối đa'), findsNothing);

    await tester.enterText(body, '${full}more words');
    await settle(tester);
    await settleUntil(tester, find.text('5.002 từ'));
    expect(
      find.text('Mỗi bài tối đa 5.000 từ. Hãy bớt 2 từ để tạo được âm thanh.'),
      findsOneWidget,
    );
    expect(tester.widget<AppButton>(create).onPressed, isNull);
    await settle(tester);
    await settle(tester);
    expect(await saved(tester, id), '${full}more words');
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn 320 dp, chữ gấp đôi, có bàn phím, nền ${brightness.name}: '
        'không tràn, gõ được', (tester) async {
      setScreen(tester, const Size(320, 640), textScale: 2);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final id = await add(tester, 'word ' * 5001);
      await pumpApp(
        tester,
        databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .go(AppRoutes.editor(id));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.showKeyboard(body);
      tester.testTextInput.enterText(_twoParagraphs);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(body.hitTestable(), findsOneWidget);

      await tester.tap(find.byTooltip('Lựa chọn khác'));
      await settle(tester);
      await tester.tap(find.text('Xem trước dạng câu'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
