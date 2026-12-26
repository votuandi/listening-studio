import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/app/theme/app_theme_extensions.dart';
import 'package:listening_studio/core/import/dialogue_import.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/features/editor/dialogue_composer.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/docx.dart';
import '../../support/import_files.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';
import '../../support/xlsx.dart';

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late CharacterRepository characters;
  late int projectId;
  late PickImportFile pick;

  setUp(() {
    db = openTestDatabase();
    segments = SegmentRepository(db);
    characters = CharacterRepository(db);
    addTearDown(db.close);
  });

  final preview = find.text('Xem trước import');
  final editor = find.text('Soạn hội thoại');
  final choice = find.text('Bài đang có nội dung');

  /// Mở màn soạn của hội thoại A, B có sẵn [lines], người nói lần lượt.
  Future<void> open(
    WidgetTester tester, {
    List<String> lines = const [],
    Size size = const Size(390, 2400),
    double textScale = 1,
  }) async {
    await runDb(tester, () async {
      final project = await ProjectRepository(db).create(
        title: 'Hotel',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      projectId = project.id;
      final cast = [
        for (final voice in ['am_puck', 'bf_emma'])
          await characters.create(projectId: projectId, voiceId: voice),
      ];
      for (final (i, text) in lines.indexed) {
        await segments.create(
          projectId: projectId,
          characterId: cast[i % 2].id,
          content: text,
        );
      }
    });
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [pickDialogueFileProvider.overrideWithValue(() => pick())],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(projectId)),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> import(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Lựa chọn khác'));
    await settle(tester);
    await tester.tap(find.text('Import Excel/CSV'));
    await settle(tester);
  }

  /// Import nội dung [csv] vào bài trống và dừng ở màn xem trước.
  Future<void> openPreview(WidgetTester tester, String csv) async {
    pick = () async => writeImportFile(csv, name: 'hoi-thoai.csv');
    await import(tester);
    await waitForImport(tester, preview);
    await settle(tester);
  }

  Finder name(String text) => find.widgetWithText(CheckboxListTile, text);
  Finder button(String label) => find.widgetWithText(AppButton, label);
  bool enabled(WidgetTester tester, String label) =>
      tester.widget<AppButton>(button(label)).onPressed != null;

  /// Ba ô số liệu: lượt hợp lệ, nhân vật, dòng bỏ qua.
  void expectStats(int turns, int characters, int skipped) {
    for (final (count, label) in [
      (turns, 'lượt hợp lệ'),
      (characters, 'nhân vật'),
      (skipped, 'dòng bỏ qua'),
    ]) {
      expect(
        find.descendant(
          of: find
              .ancestor(of: find.text(label), matching: find.byType(Column))
              .first,
          matching: find.text('$count'),
        ),
        findsOneWidget,
        reason: label,
      );
    }
  }

  Future<List<String>> saved(WidgetTester tester) => runDb(tester, () async {
    final names = {
      for (final c in await characters.getByProject(projectId)) c.id: c.name,
    };
    return [
      for (final s in await segments.getByProject(projectId))
        '${names[s.characterId]}: ${s.content}',
    ];
  });
  Future<List<String>> cast(WidgetTester tester) => runDb(
    tester,
    () async => [
      for (final c in await characters.getByProject(projectId)) c.name,
    ],
  );

  testWidgets('journey: file Excel 24 lượt, 3 nhân vật, dòng 17 bị bỏ qua', (
    tester,
  ) async {
    pick = () async => copyImportFixture('excel_hotel.xlsx');
    await open(tester, size: const Size(390, 3200));
    await import(tester);
    await waitForImport(tester, preview);
    await settle(tester);
    expect(choice, findsNothing);
    expect(find.text('excel_hotel.xlsx · Sheet1'), findsOneWidget);
    expectStats(24, 3, 1);
    expect(find.text('Xem trước 25 dòng'), findsOneWidget);
    for (final label in ['Receptionist', 'Guest', 'Manager']) {
      expect(name(label), findsOneWidget);
    }
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );

    // Dòng lỗi có nền vàng và biểu tượng cảnh báo.
    final skipped = find.text(
      'Manager · lời thoại trống, dòng này sẽ bị bỏ qua',
    );
    expect(skipped, findsOneWidget);
    final row = find
        .ancestor(of: skipped, matching: find.byType(DecoratedBox))
        .first;
    expect(
      (tester.widget<DecoratedBox>(row).decoration as BoxDecoration).color,
      AppColors.of(tester.element(row)).warning,
    );
    expect(find.descendant(of: row, matching: find.text('17')), findsOneWidget);
    expect(
      find.descendant(
        of: row,
        matching: find.byIcon(Icons.warning_amber_outlined),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Import 24 lượt'));
    await settle(tester);
    expect(preview, findsNothing);
    expect(editor, findsOneWidget);
    expect(find.text('Đã import 24 lượt'), findsOneWidget);
    expect(find.text('24 lượt'), findsOneWidget);
    expect(find.byType(DialogueBubble), findsNWidgets(24));
    for (final label in ['Receptionist', 'Guest', 'Manager']) {
      expect(find.widgetWithText(ActionChip, label), findsWidgets);
    }
    expect(await cast(tester), ['Receptionist', 'Guest', 'Manager']);
    final lines = await saved(tester);
    expect(lines, hasLength(24));
    expect(
      lines.first,
      'Receptionist: Good morning, Riverside Hotel. How can I help you?',
    );
  });

  testWidgets('chọn sheet khác: số liệu và nội dung theo sheet đó', (
    tester,
  ) async {
    pick = () async => copyImportFixture('excel_hotel.xlsx');
    await open(tester);
    await import(tester);
    await waitForImport(tester, preview);
    await settle(tester);
    await tap(tester, find.text('Sheet2'));
    expect(find.text('excel_hotel.xlsx · Sheet2'), findsOneWidget);
    expectStats(1, 1, 0);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    await tap(tester, find.text('Import 1 lượt'));
    expect(await saved(tester), ['Tom: Hello from sheet two.']);
    // Hội thoại luôn có ít nhất hai nhân vật.
    expect(await cast(tester), ['Tom', 'B']);
  });

  testWidgets('bật tắt "Dòng đầu là tiêu đề"', (tester) async {
    await open(tester);
    await openPreview(tester, 'Speaker;Line\nTom;Hi.\nAnn;Bye.');
    expect(find.text('hoi-thoai.csv'), findsOneWidget);
    expectStats(2, 2, 0);
    await tap(tester, find.text('Dòng đầu là tiêu đề'));
    expectStats(3, 3, 0);
    expect(name('Speaker'), findsOneWidget);
    await tap(tester, find.text('Dòng đầu là tiêu đề'));
    await tap(tester, find.text('Import 2 lượt'));
    expect(await saved(tester), ['Tom: Hi.', 'Ann: Bye.']);
  });

  testWidgets('tên khác hoa thường là một, tên trống theo dòng trên', (
    tester,
  ) async {
    await open(tester);
    await openPreview(tester, 'Tom,One.\ntom ,Two.\n,Three.\nAnn,Four.\n,\n');
    expectStats(4, 2, 0);
    await tap(tester, find.text('Import 4 lượt'));
    expect(await saved(tester), [
      'Tom: One.',
      'Tom: Two.',
      'Tom: Three.',
      'Ann: Four.',
    ]);
  });

  const fiveNames = 'Tom,1\nTommy,2\nAnn,3\nBob,4\nEve,5';
  const tooMany = 'Tối đa 4 nhân vật. Đang có 5 tên, hãy gộp hoặc bỏ bớt.';

  testWidgets('5 tên: chặn; gộp Tom với Tommy thì import được', (tester) async {
    await open(tester);
    await openPreview(tester, fiveNames);
    expect(find.text(tooMany), findsOneWidget);
    expect(enabled(tester, 'Import 5 lượt'), isFalse);
    expect(enabled(tester, 'Gộp'), isFalse);
    expect(enabled(tester, 'Bỏ'), isFalse);

    await tap(tester, name('Tommy'));
    expect(enabled(tester, 'Gộp'), isFalse);
    await tap(tester, name('Tom'));
    await tap(tester, button('Gộp'));
    expect(find.text(tooMany), findsNothing);
    expect(name('Tommy'), findsNothing);
    expect(
      find.descendant(of: name('Tom'), matching: find.text('2 lượt')),
      findsOneWidget,
    );
    expectStats(5, 4, 0);

    await tap(tester, button('Import 5 lượt'));
    expect(await cast(tester), ['Tom', 'Ann', 'Bob', 'Eve']);
    expect((await saved(tester)).take(2), ['Tom: 1', 'Tom: 2']);
  });

  testWidgets('5 tên: bỏ một tên thì lượt của tên đó bị bỏ, đặt lại được', (
    tester,
  ) async {
    await open(tester);
    await openPreview(tester, fiveNames);
    expect(button('Đặt lại'), findsNothing);
    await tap(tester, name('Eve'));
    await tap(tester, button('Bỏ'));
    expectStats(4, 4, 1);
    expect(
      find.text('Eve · đã bỏ nhân vật, dòng này sẽ bị bỏ qua'),
      findsOneWidget,
    );
    await tap(tester, button('Đặt lại'));
    expect(find.text(tooMany), findsOneWidget);
    await tap(tester, name('Tommy'));
    await tap(tester, button('Bỏ'));
    await tap(tester, button('Import 4 lượt'));
    expect(await saved(tester), ['Tom: 1', 'Ann: 3', 'Bob: 4', 'Eve: 5']);
  });

  testWidgets('tên quá 30 ký tự: chặn, gộp vào tên khác thì được', (
    tester,
  ) async {
    final long = 'Nguyễn' * 6;
    await open(tester);
    await openPreview(tester, '$long,1\nTom,2');
    expect(find.textContaining('dài tối đa 30 ký tự'), findsOneWidget);
    expect(enabled(tester, 'Import 2 lượt'), isFalse);
    await tap(tester, name(long));
    await tap(tester, name('Tom'));
    await tap(tester, button('Gộp'));
    await tap(tester, button('Import 2 lượt'));
    expect(await saved(tester), ['Tom: 1', 'Tom: 2']);
  });

  testWidgets('không có lời thoại, hoặc quá 5.000 từ: chặn kèm lý do', (
    tester,
  ) async {
    await open(tester);
    await openPreview(tester, 'Tom\nAnn');
    expect(find.textContaining('Không có lời thoại nào'), findsOneWidget);
    expect(enabled(tester, 'Import 0 lượt'), isFalse);
    await tap(tester, button('Huỷ'));
    await openPreview(tester, 'Tom,${'word ' * 5001}');
    expect(find.textContaining('File có 5.001 từ'), findsOneWidget);
    expect(enabled(tester, 'Import 1 lượt'), isFalse);
  });

  group('bài đang có nội dung', () {
    const file = 'Guest,New one.\nb,New two.';

    Future<void> choose(WidgetTester tester, String label) async {
      pick = () async => writeImportFile(file, name: 'hoi-thoai.csv');
      await import(tester);
      await waitForImport(tester, choice);
      await settle(tester);
      expect(
        find.text(
          'Bạn muốn đưa lời thoại trong file hoi-thoai.csv vào thế nào?',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text(label));
    }

    testWidgets('Thay thế nội dung', (tester) async {
      await open(tester, lines: ['Old one.', 'Old two.']);
      await choose(tester, 'Thay thế nội dung');
      await tap(tester, button('Import 2 lượt'));
      expect(await saved(tester), ['Guest: New one.', 'b: New two.']);
      expect(find.byType(DialogueBubble), findsNWidgets(2));
      // B trùng tên nên giữ giọng đã gán, Guest là người mới nên app gán giúp.
      final voices = await runDb(
        tester,
        () => characters.getByProject(projectId),
      );
      expect([for (final c in voices) c.voiceId], ['bm_george', 'bf_emma']);
    });

    testWidgets('Chèn vào cuối', (tester) async {
      await open(tester, lines: ['Old one.', 'Old two.']);
      await choose(tester, 'Chèn vào cuối');
      expect(
        find.text('Đang có trong bài · 1 lượt trong file'),
        findsOneWidget,
      );
      await tap(tester, button('Import 2 lượt'));
      expect(await saved(tester), [
        'A: Old one.',
        'B: Old two.',
        'Guest: New one.',
        'B: New two.',
      ]);
      expect(find.text('4 lượt'), findsOneWidget);
    });

    testWidgets('chèn mà quá 4 người: gộp tên trong file vào người của bài', (
      tester,
    ) async {
      await open(tester, lines: ['Old one.']);
      pick = () async => writeImportFile('X,1\nY,2\nZ,3', name: 'a.csv');
      await import(tester);
      await waitForImport(tester, choice);
      await settle(tester);
      await tap(tester, find.text('Chèn vào cuối'));
      expect(find.text(tooMany), findsOneWidget);
      // Người của bài không bỏ được, và không gộp hai người của bài.
      await tap(tester, name('A'));
      expect(enabled(tester, 'Bỏ'), isFalse);
      await tap(tester, name('B'));
      expect(enabled(tester, 'Gộp'), isFalse);
      await tap(tester, name('B'));
      await tap(tester, name('X'));
      await tap(tester, button('Gộp'));
      await tap(tester, button('Import 3 lượt'));
      expect(await saved(tester), ['A: Old one.', 'A: 1', 'Y: 2', 'Z: 3']);
    });

    for (final (step, dismiss) in [
      ('Huỷ ở hộp thoại', (WidgetTester t) => t.tap(find.text('Huỷ'))),
      ('Back ở hộp thoại', (WidgetTester t) => t.binding.handlePopRoute()),
    ]) {
      testWidgets('$step: bài giữ nguyên', (tester) async {
        await open(tester, lines: ['Old one.']);
        pick = () async => writeImportFile(file, name: 'a.csv');
        await import(tester);
        await waitForImport(tester, choice);
        await settle(tester);
        await dismiss(tester);
        await settle(tester);
        expect(choice, findsNothing);
        expect(preview, findsNothing);
        expect(await saved(tester), ['A: Old one.']);
      });
    }

    testWidgets('Huỷ và Back ở màn xem trước: bài giữ nguyên', (tester) async {
      await open(tester, lines: ['Old one.']);
      for (final leave in [
        () => tester.tap(button('Huỷ')),
        () => tester.tap(find.byType(BackButton).last),
        () => tester.binding.handlePopRoute(),
      ]) {
        await choose(tester, 'Thay thế nội dung');
        expect(preview, findsOneWidget);
        await leave();
        await settle(tester);
        expect(editor, findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(await saved(tester), ['A: Old one.']);
      }
    });

    testWidgets('không ghi được: báo lỗi, ở lại màn xem trước, thử lại được', (
      tester,
    ) async {
      await open(tester, lines: ['Old one.']);
      await runDb(
        tester,
        () => db.customStatement(
          'CREATE TRIGGER fail BEFORE INSERT ON segments '
          "WHEN NEW.text = 'New two.' BEGIN SELECT RAISE(ABORT, 'x'); END",
        ),
      );
      await choose(tester, 'Thay thế nội dung');
      await tap(tester, button('Import 2 lượt'));
      expect(preview, findsOneWidget);
      expect(
        find.text('Chưa lưu được lượt thoại, hãy thử lại'),
        findsOneWidget,
      );
      expect(await saved(tester), ['A: Old one.']);
      expect(await cast(tester), ['A', 'B']);
      await runDb(tester, () => db.customStatement('DROP TRIGGER fail'));
      await tap(tester, button('Import 2 lượt'));
      expect(await saved(tester), ['Guest: New one.', 'b: New two.']);
    });
  });

  testWidgets('chữ đang sửa được lưu trước khi chèn, chữ gõ dở còn lại', (
    tester,
  ) async {
    await open(tester, lines: ['Old one.']);
    final line = find.descendant(
      of: find.byType(DialogueComposer),
      matching: find.byType(EditableText),
    );
    await tester.enterText(line, 'Đang gõ');
    await tester.pump();
    await tap(tester, find.text('Old one.'));
    await tester.enterText(line, 'Old one, edited.');
    await tester.pump();
    pick = () async => writeImportFile('Tom,New.', name: 'a.csv');
    await import(tester);
    await waitForImport(tester, choice);
    await settle(tester);
    await tap(tester, find.text('Chèn vào cuối'));
    await tap(tester, button('Import 1 lượt'));
    expect(await saved(tester), ['A: Old one, edited.', 'Tom: New.']);
    expect(tester.widget<EditableText>(line).controller.text, 'Đang gõ');
  });

  testWidgets('file .xls: hộp thoại và hướng dẫn của US-15, bài giữ nguyên', (
    tester,
  ) async {
    await open(tester, lines: ['Old one.']);
    pick = () async => copyImportFixture('excel97.xls');
    final log = await captureLog(() async {
      await import(tester);
      await waitForImport(
        tester,
        find.text(
          'Định dạng .xls cũ chưa được hỗ trợ. Mở file trong Excel/WPS → Lưu '
          'thành → .xlsx hoặc .csv rồi import lại.',
        ),
      );
    });
    expect(log, ['Import failed (picker): ImportException(unsupportedXls)']);
    await settle(tester);
    await tap(tester, find.text('Xem hướng dẫn'));
    expect(find.text('Chuyển file .xls sang .xlsx hoặc .csv'), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await settle(tester);
    expect(await saved(tester), ['A: Old one.']);
  });

  testWidgets('file hỏng, quá nhiều dòng: báo lỗi rồi chọn lại được', (
    tester,
  ) async {
    await open(tester);
    for (final (file, message) in [
      (
        writeImportBytes(docx(p('Hi')), name: 'a.xlsx'),
        'Không đọc được file này',
      ),
      (
        writeImportBytes(
          xlsx({'A': xlsxRow(10001, 'Tom', 'Hi.')}),
          name: 'a.xlsx',
        ),
        'File có hơn 10.000 dòng nên không import được. Hãy chia thành nhiều '
            'file.',
      ),
    ]) {
      pick = () async => file;
      await import(tester);
      await waitForImport(tester, find.text(message));
      await settle(tester);
    }
    await openPreview(tester, 'Tom,Hi.');
  });

  testWidgets('đang chọn thì khoá mục Import, huỷ chọn thì như cũ', (
    tester,
  ) async {
    final picked = Completer<ImportFile?>();
    var calls = 0;
    pick = () {
      calls++;
      return picked.future;
    };
    await open(tester);
    await import(tester);
    expect(find.text('Đang đọc file…'), findsOneWidget);
    await import(tester);
    expect(calls, 1);
    await tester.binding.handlePopRoute();
    picked.complete(null);
    await settle(tester);
    expect(find.text('Đã tự lưu'), findsOneWidget);
    expect(preview, findsNothing);
  });

  testWidgets('vừa màn hẹp, cỡ chữ lớn, tên file và tên sheet dài', (
    tester,
  ) async {
    pick = () async => writeImportBytes(
      xlsx({
        for (final sheet in [
          'Hội thoại ở khách sạn 1',
          'Hội thoại ở khách sạn 2',
        ])
          sheet: xlsxRows([
            for (final name in ['Tom', 'Tommy', 'a' * 30, 'b' * 31, 'Eve'])
              (name, 'Good morning, how can I help you today? ' * 4),
            ('Tom', ''),
            ('', ''),
            ('Eve', 'Bye.'),
          ]),
      }),
      name: '${'hoi-thoai-' * 15}.xlsx',
    );
    await open(tester, size: const Size(320, 568), textScale: 2);
    await import(tester);
    await waitForImport(tester, preview);
    await settle(tester);
    expect(tester.takeException(), isNull);
    final list = find.byType(CustomScrollView).last;
    for (var i = 0; i < 25; i++) {
      await tester.drag(list, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Dòng trống, sẽ bị bỏ qua'), findsOneWidget);
  });
}
