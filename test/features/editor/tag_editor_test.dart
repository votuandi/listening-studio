import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/render/render_queue.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/editor/dialogue_composer.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_preview.dart';
import '../../support/fake_render.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/patience.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late FakePreviewEngine engine;
  late List<FakePcmPlayer> players;
  late FakeRenderQueue queue;
  late int id;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    segments = SegmentRepository(db);
    engine = FakePreviewEngine();
    players = [];
    queue = FakeRenderQueue();
  });

  Future<void> addPassage(WidgetTester tester, [String text = '']) =>
      runDb(tester, () async {
        final project = await ProjectRepository(db).create(
          title: 'Farm',
          type: ProjectType.passage,
          accent: ProjectAccent.us,
        );
        id = project.id;
        await segments.savePassage(id, text);
      });

  Future<void> addDialogue(WidgetTester tester, List<String> lines) =>
      runDb(tester, () async {
        final project = await ProjectRepository(db).create(
          title: 'Hotel',
          type: ProjectType.dialogue,
          accent: ProjectAccent.us,
        );
        id = project.id;
        final characters = CharacterRepository(db);
        final cast = [
          for (final name in ['Anna', 'Ben'])
            await characters.create(projectId: id, name: name),
        ];
        for (final (i, text) in lines.indexed) {
          await segments.create(
            projectId: id,
            characterId: cast[i % 2].id,
            content: text,
          );
        }
      });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
    double textScale = 1,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      downloads: FakeVoicePackDownloads(const VoicePackReady(), {
        VoicePack.standard,
      }),
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        ...previewOverrides(engine, players),
        renderQueueProvider.overrideWith(() => queue),
      ],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(id)),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  final body = find.byType(EditableText).last;
  final line = find.descendant(
    of: find.byType(DialogueComposer),
    matching: find.byType(EditableText),
  );
  Finder tagButton(String label) => find.widgetWithText(ActionChip, label);
  TextEditingValue value(WidgetTester tester, Finder field) =>
      tester.widget<EditableText>(field).controller.value;

  /// Gõ thêm [text] tại con trỏ, như bàn phím.
  Future<void> type(WidgetTester tester, Finder field, String text) async {
    final now = value(tester, field);
    final start = now.selection.start;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: now.text.replaceRange(start, now.selection.end, text),
        selection: TextSelection.collapsed(offset: start + text.length),
      ),
    );
    await tester.pump();
  }

  void select(WidgetTester tester, Finder field, String text) {
    final controller = tester.widget<EditableText>(field).controller;
    final start = controller.text.indexOf(text);
    controller.selection = TextSelection(
      baseOffset: start,
      extentOffset: start + text.length,
    );
  }

  /// Kiểu chữ của [text] trong ô soạn.
  TextStyle? styleOf(WidgetTester tester, Finder field, String text) {
    final editable = tester.state<EditableTextState>(field);
    TextStyle? found;
    editable.renderEditable.text!.visitChildren((span) {
      if (span is TextSpan && span.text == text) found = span.style;
      return found == null;
    });
    return found;
  }

  Future<void> hear(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      engine.finish();
      await settle(tester);
    }
  }

  testWidgets('đoạn văn, journey 1 và 2: bấm Đánh vần, gõ chữ, tag màu tím; '
      'nghe thử đọc từng chữ', (tester) async {
    await addPassage(tester);
    await open(tester);
    await tester.tap(body);
    await tester.pump();
    await type(tester, body, 'My surname is ');
    await tap(tester, tagButton('Đánh vần'));
    expect(value(tester, body).text, 'My surname is {spell:}');
    await type(tester, body, 'WALLACE');
    const typed = 'My surname is {spell:WALLACE}';
    expect(value(tester, body).text, typed);
    final style = styleOf(tester, body, '{spell:WALLACE}')!;
    final scheme = Theme.of(tester.element(body)).colorScheme;
    expect(style.color, scheme.onPrimaryContainer);
    expect(style.backgroundColor, scheme.primaryContainer);
    await settle(tester);
    expect(await runDb(tester, () => segments.readPassage(id)), typed);
    // Số từ không tính cú pháp.
    expect(find.text('4 từ'), findsOneWidget);

    await tap(tester, find.byTooltip('Lựa chọn khác'));
    await tap(tester, find.text('Xem trước dạng câu'));
    expect(
      find.text('Đọc là: My surname is, W, A, double L, A, C, E.'),
      findsOneWidget,
    );
    await tap(tester, find.byTooltip('Nghe câu 1'));
    await hear(tester, 5);
    expect(
      [for (final r in engine.requests) r.text],
      ['My surname is', 'W.', 'A.', 'double L.', 'C.', 'E.'],
    );
  });

  testWidgets('đoạn văn, journey 4: [pause 10 thiếu ngoặc: gạch chân đỏ, giải '
      'thích, nút Tạo âm thanh đưa tới chỗ lỗi', (tester) async {
    await addPassage(tester);
    await open(tester);
    await tester.enterText(body, 'Wait [pause 10');
    await settle(tester);
    final error = Theme.of(tester.element(body)).colorScheme.error;
    final style = styleOf(tester, body, '[pause 10')!;
    expect(style.decoration, TextDecoration.underline);
    expect(style.decorationColor, error);
    const why = 'Tag thiếu dấu ] ở cuối, ví dụ [pause 3]';
    expect(find.text(why), findsOneWidget);
    final button = find.widgetWithText(AppButton, 'Có 1 lỗi tag – xem');
    expect(button, findsOneWidget);
    expect(find.widgetWithText(AppButton, 'Tạo âm thanh'), findsNothing);

    // Con trỏ ở chỗ khác thì lời giải thích ẩn đi.
    tester.widget<EditableText>(body).controller.selection =
        const TextSelection.collapsed(offset: 0);
    tester.widget<EditableText>(body).focusNode.unfocus();
    await settle(tester);
    expect(find.text(why), findsNothing);
    await tap(tester, button);
    expect(queue.calls, isEmpty);
    expect(value(tester, body).selection.extentOffset, 14);
    expect(tester.widget<EditableText>(body).focusNode.hasFocus, isTrue);
    expect(find.text(why), findsOneWidget);

    await type(tester, body, ']');
    await settle(tester);
    expect(find.text(why), findsNothing);
    await tap(tester, find.widgetWithText(AppButton, 'Tạo âm thanh'));
    expect(queue.calls, ['start']);
  });

  testWidgets('đoạn văn: bọc chữ đang chọn, hoàn tác một bước, làm lại', (
    tester,
  ) async {
    await addPassage(tester, 'I am SMITH, call 0912.');
    await open(tester);
    await tester.tap(body);
    await tester.pump();
    select(tester, body, 'SMITH');
    await tap(tester, tagButton('Đánh vần'));
    const spelled = 'I am {spell:SMITH}, call 0912.';
    expect(value(tester, body).text, spelled);
    select(tester, body, '0912');
    await tap(tester, tagButton('Đọc số'));
    const both = 'I am {spell:SMITH}, call {digits:0912}.';
    expect(value(tester, body).text, both);

    await tap(tester, find.byTooltip('Hoàn tác'));
    expect(value(tester, body).text, spelled);
    await tap(tester, find.byTooltip('Hoàn tác'));
    expect(value(tester, body).text, 'I am SMITH, call 0912.');
    await tap(tester, find.byTooltip('Làm lại'));
    await tap(tester, find.byTooltip('Làm lại'));
    expect(value(tester, body).text, both);

    // Đoạn chọn chứa tag khác: báo, không đổi chữ.
    select(tester, body, 'am {spell:SMITH}');
    await tap(tester, tagButton('Đọc khác'));
    expect(value(tester, body).text, both);
    expect(find.textContaining('không chứa tag khác'), findsOneWidget);
  });

  testWidgets('bấm Nghỉ rồi gõ số giây thay số có sẵn', (tester) async {
    await addPassage(tester, 'Listen.');
    await open(tester);
    await tester.tap(body);
    await tester.pump();
    tester.widget<EditableText>(body).controller.selection =
        const TextSelection.collapsed(offset: 7);
    await tap(tester, tagButton('Nghỉ'));
    expect(value(tester, body).text, 'Listen.[pause 2]');
    await type(tester, body, '15');
    expect(value(tester, body).text, 'Listen.[pause 15]');
  });

  testWidgets('bộ gõ tiếng Việt: phần đang soạn không bị mất khi tô màu', (
    tester,
  ) async {
    await addPassage(tester);
    await open(tester);
    await tester.tap(body);
    await tester.pump();
    const before = '{spell:SMITH} ';
    for (final word in ['t', 'te', 'tê', 'tên']) {
      final next = TextEditingValue(
        text: '$before$word',
        selection: TextSelection.collapsed(offset: before.length + word.length),
        composing: TextRange(
          start: before.length,
          end: before.length + word.length,
        ),
      );
      tester.testTextInput.updateEditingValue(next);
      await tester.pump();
      expect(value(tester, body), next);
      expect(styleOf(tester, body, word)!.decoration, TextDecoration.underline);
    }
  });

  testWidgets('nghe thử câu có tag sai: báo lỗi, không đọc cú pháp', (
    tester,
  ) async {
    await addPassage(tester, 'I am {spell:}. Bye.');
    await open(tester);
    await tap(tester, find.byTooltip('Lựa chọn khác'));
    await tap(tester, find.text('Xem trước dạng câu'));
    expect(find.text('Tag chưa có chữ để đọc'), findsOneWidget);
    await tap(tester, find.byTooltip('Nghe câu 1'));
    expect(engine.requests, isEmpty);
    expect(find.text('Có 1 lỗi tag, hãy sửa rồi nghe lại'), findsOneWidget);
    await tap(tester, find.byTooltip('Nghe câu 2'));
    expect(engine.requests.single.text, 'Bye.');
  });

  testWidgets('đoạn chỉ có [pause N] không thành câu và không có nút nghe', (
    tester,
  ) async {
    await addPassage(tester, 'One.\n\n[pause 3]\n\nTwo.');
    await open(tester);
    expect(find.text('2 đoạn · 2 câu'), findsOneWidget);
    await tap(tester, find.byTooltip('Lựa chọn khác'));
    await tap(tester, find.text('Xem trước dạng câu'));
    expect(find.byTooltip('Nghe câu 2'), findsOneWidget);
    expect(find.byTooltip('Nghe câu 3'), findsNothing);
    expect(find.text('[pause 3]'), findsNothing);
  });

  testWidgets('lượt chỉ có [pause N] hay dấu câu: giữ lượt, ẩn nút nghe; cả '
      'bài như vậy thì không tạo được', (tester) async {
    await addDialogue(tester, ['One.', '[pause 3]', '...']);
    await open(tester);
    expect(find.byType(DialogueBubble), findsNWidgets(3));
    expect(find.byTooltip('Nghe lượt 1'), findsOneWidget);
    expect(find.byTooltip('Nghe lượt 2'), findsNothing);
    expect(find.byTooltip('Nghe lượt 3'), findsNothing);
    final create = find.widgetWithText(AppButton, 'Tạo âm thanh');
    expect(tester.widget<AppButton>(create).onPressed, isNotNull);

    await tap(tester, find.text('One.'));
    await tester.enterText(line, '[pause 1]');
    await tap(tester, find.byTooltip('Sửa xong'));
    expect(find.byType(DialogueBubble), findsNWidgets(3));
    expect(find.byTooltip('Nghe lượt 1'), findsNothing);
    expect(tester.widget<AppButton>(create).onPressed, isNull);
  });

  testWidgets('đoạn văn không có gì để đọc: không tạo được, câu chỉ có dấu '
      'câu không có nút nghe', (tester) async {
    await addPassage(tester, '...\n\n[pause 3]');
    await open(tester);
    final create = find.widgetWithText(AppButton, 'Tạo âm thanh');
    expect(tester.widget<AppButton>(create).onPressed, isNull);
    await tap(tester, find.byTooltip('Lựa chọn khác'));
    await tap(tester, find.text('Xem trước dạng câu'));
    expect(find.text('...'), findsOneWidget);
    expect(find.byTooltip('Nghe câu 1'), findsNothing);
  });

  testWidgets('bài dài: gõ phím không đo lại ngay, dừng gõ thì số liệu đúng, '
      'xem trước luôn theo chữ mới nhất', (tester) async {
    final text = 'My name is {spell:TOM} and I live near York today. ' * 400;
    await addPassage(tester, text);
    await open(tester);
    expect(find.text('4.000 từ'), findsOneWidget);
    await tester.enterText(body, '$text Two more [pause');
    await tester.pump();
    expect(find.text('4.000 từ'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await settleUntil(tester, find.text('4.003 từ'));
    expect(find.text('Có 1 lỗi tag – xem'), findsOneWidget);

    await tester.enterText(body, 'Start here. $text');
    await tester.pump();
    await tester.tap(find.byTooltip('Lựa chọn khác'));
    await tester.pump(const Duration(milliseconds: 10));
    await settle(tester);
    await tap(tester, find.text('Xem trước dạng câu'));
    await settleUntil(tester, find.text('Start here.'));
  });

  testWidgets('đang sửa lượt thành chỉ còn [pause N]: nút nghe ẩn ngay, gõ chữ '
      'lại thì hiện', (tester) async {
    await addDialogue(tester, ['Hello.', 'Bye.']);
    await open(tester);
    await tap(tester, find.text('Hello.'));
    await tester.enterText(line, '[pause 3]');
    await tester.pump();
    expect(find.byTooltip('Nghe lượt 1'), findsNothing);
    await tester.enterText(line, '[pause 3] {say:♥|love}');
    await tester.pump();
    await tap(tester, find.byTooltip('Nghe lượt 1'));
    await settle(tester);
    expect(engine.requests.single.text, 'love');
  });

  testWidgets('nghe lượt rất dài: chuẩn bị ở isolate khác rồi mới đọc', (
    tester,
  ) async {
    await addDialogue(tester, [
      'My name is {spell:TOM} and I live near York today. ' * 300,
    ]);
    await open(tester);
    await tap(tester, find.byTooltip('Nghe lượt 1'));
    // Đồng hồ giả không làm isolate chạy, nên tới đây chưa thể có câu nào.
    expect(engine.requests, isEmpty);
    final patience = Patience();
    while (engine.requests.isEmpty && !patience.isOver) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(engine.requests.single.text, 'My name is');
  });

  testWidgets('đoạn văn: vừa gõ quá 5.000 từ hay hỏng tag mà bấm Tạo ngay thì '
      'không tạo', (tester) async {
    final full = 'word ' * 5000;
    await addPassage(tester, full);
    await open(tester);
    final create = find.widgetWithText(AppButton, 'Tạo âm thanh');
    for (final (text, seen) in [
      ('${full}more', find.textContaining('Hãy bớt 1 từ')),
      ('word [pause ${full.substring(100)}', find.textContaining('lỗi tag')),
      ('[pause 3] ${'. ' * 2000}', find.textContaining('nhập nội dung')),
    ]) {
      await tester.enterText(body, full);
      await settle(tester);
      await settleUntil(tester, find.text('5.000 từ'));
      await tester.enterText(body, text);
      await tester.pump(const Duration(milliseconds: 20));
      // Thông báo của lần trước có thể còn che nút.
      tester.widget<AppButton>(create).onPressed!();
      await settle(tester);
      await settleUntil(tester, seen);
      expect(queue.calls, isEmpty);
    }
  });

  testWidgets('đoạn văn dài: gõ liên tục vẫn được đo lại', (tester) async {
    final text = 'word ' * 1000;
    await addPassage(tester, text);
    await open(tester);
    for (var i = 1; i <= 8; i++) {
      await tester.enterText(body, '$text${'x ' * i}');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
    }
    expect(find.text('1.000 từ'), findsNothing);
  });

  testWidgets('hội thoại: vừa gõ quá 5.000 từ mà bấm Tạo ngay thì không tạo', (
    tester,
  ) async {
    await addDialogue(tester, ['Hi there.', ('word ' * 4997).trim()]);
    await open(tester);
    final state = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Tạo âm thanh'),
    );
    expect(state.onPressed, isNotNull);
    await tap(tester, find.text('Hi there.'));
    await tester.enterText(line, 'Hi there my friends.');
    await tester.pump();
    state.onPressed!();
    await settle(tester);
    await settleUntil(tester, find.textContaining('Hãy bớt'));
    expect(queue.calls, isEmpty);
  });

  testWidgets('câu chỉ có ký hiệu nhưng đọc thành chữ vẫn nghe được', (
    tester,
  ) async {
    await addPassage(tester, '{say:♥|love}');
    await open(tester);
    await tap(tester, find.byTooltip('Lựa chọn khác'));
    await tap(tester, find.text('Xem trước dạng câu'));
    await tap(tester, find.byTooltip('Nghe câu 1'));
    expect(engine.requests.single.text, 'love');
  });

  testWidgets('hội thoại: thanh tag ở ô soạn, bọc chữ, thêm lượt, nghe cả '
      'khoảng nghỉ giữa câu', (tester) async {
    await addDialogue(tester, []);
    await open(tester);
    expect(tagButton('Đánh vần'), findsNothing);
    await tester.tap(line);
    await settle(tester);
    await type(tester, line, 'I am ANN. Bye.');
    select(tester, line, 'ANN');
    await tap(tester, tagButton('Đánh vần'));
    await tap(tester, find.byTooltip('Thêm lượt thoại'));
    const text = 'I am {spell:ANN}. Bye.';
    final bubble = tester.widget<DialogueBubble>(find.byType(DialogueBubble));
    expect(bubble.text, text);
    expect(find.text(text), findsOneWidget);
    await tap(tester, find.byTooltip('Nghe lượt 1'));
    await hear(tester, 3);
    await settleUntil(
      tester,
      find.byWidgetPredicate((w) => w is DialogueBubble && w.isPlaying),
    );
    expect(
      [for (final r in engine.requests) r.text],
      ['I am', 'A.', 'double N.', 'Bye.'],
    );
  });

  testWidgets('hội thoại: nút báo tổng số lỗi, mở đúng lượt sai, bấm tiếp thì '
      'sang lỗi kế', (tester) async {
    await addDialogue(tester, [
      for (var i = 1; i <= 30; i++)
        switch (i) {
          20 => 'Say {spell:} and {digits:x} now',
          28 => 'Wait [pause 99]',
          _ => 'Line $i.',
        },
    ]);
    await open(tester);
    final button = find.widgetWithText(AppButton, 'Có 3 lỗi tag – xem');
    final scroll = find.byType(CustomScrollView).last;
    Future<void> press() async {
      await tester.drag(scroll, const Offset(0, 5000));
      await settle(tester);
      await tap(tester, button);
    }

    await press();
    expect(find.text('Sửa lượt 20:'), findsOneWidget);
    expect(find.text('Tag chưa có chữ để đọc'), findsOneWidget);
    expect(find.textContaining('{spell:}').hitTestable(), findsWidgets);
    await press();
    expect(find.text('Sửa lượt 20:'), findsOneWidget);
    expect(find.textContaining('chỉ nhận chữ số'), findsOneWidget);
    await press();
    expect(find.text('Sửa lượt 28:'), findsOneWidget);
    expect(find.text('Khoảng nghỉ phải từ 0.1 đến 60 giây'), findsOneWidget);
    await press();
    expect(find.text('Sửa lượt 20:'), findsOneWidget);
    expect(queue.calls, isEmpty);
  });

  testWidgets('hội thoại: vừa gõ hỏng tag mà bấm Tạo âm thanh ngay thì không '
      'tạo', (tester) async {
    await addDialogue(tester, ['One.', 'Two.']);
    await open(tester);
    await tap(tester, find.text('Two.'));
    await tester.enterText(line, 'Two [pause');
    await tester.pump();
    await tester.tap(find.widgetWithText(AppButton, 'Tạo âm thanh'));
    await settle(tester);
    expect(queue.calls, isEmpty);
    expect(find.text('Có 1 lỗi tag – xem'), findsOneWidget);
  });

  for (final isDialogue in [false, true]) {
    testWidgets(
      'màn 320 dp, chữ gấp đôi, ${isDialogue ? 'hội thoại' : 'đoạn '
                'văn'}: không tràn, chạm được, đủ tương phản',
      (tester) async {
        final semantics = tester.ensureSemantics();
        const text = 'A {spell:AB} {digits:12} {say:a|b} [pause 2] [pause';
        isDialogue
            ? await addDialogue(tester, [text])
            : await addPassage(tester, text);
        await open(tester, size: const Size(320, 900), textScale: 2);
        final field = isDialogue ? line : body;
        await tester.tap(field);
        await settle(tester);
        await tester.enterText(field, text);
        await settle(tester);
        expect(tester.takeException(), isNull);
        for (final label in ['Nghỉ', 'Đánh vần', 'Đọc số', 'Đọc khác']) {
          await tester.ensureVisible(tagButton(label));
          await settle(tester);
          expect(tagButton(label).hitTestable(), findsOneWidget);
        }
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        semantics.dispose();
      },
    );
  }
}
