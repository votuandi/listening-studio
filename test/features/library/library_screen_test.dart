import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/dialogue_import.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/core/import/passage_import.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/features/library/library_controller.dart';
import 'package:listening_studio/features/library/project_card.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/import_files.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _longTitle =
    'Bài nghe giữa kỳ lớp 8 phần 1 nghe và chọn đáp án đúng cho từng câu hỏi '
    'về đặt phòng khách sạn';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<Project> add(
    WidgetTester tester,
    String title, {
    ProjectType type = ProjectType.passage,
    DateTime? at,
  }) => runDb(
    tester,
    () => ProjectRepository(
      db,
      clock: () => at ?? DateTime.now(),
    ).create(title: title, type: type, accent: ProjectAccent.us),
  );

  Future<void> open(WidgetTester tester) async {
    await pumpApp(
      tester,
      databaseOverrides: [
        appDatabaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
      ],
    );
    await settle(tester);
  }

  /// Tiêu đề các thẻ đang dựng, từ trên xuống.
  List<String> titles(WidgetTester tester) => [
    for (final card in tester.widgetList<ProjectCard>(find.byType(ProjectCard)))
      card.summary.project.title,
  ];

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  final fab = find.byType(FloatingActionButton);
  Finder chip(String label) => find.widgetWithText(FilterChip, label);
  Finder option(String label) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(label));
  final titleInput = find.byType(EditableText).first;
  final bodyInput = find.byType(EditableText).last;
  EditableText input(WidgetTester tester, Finder finder) =>
      tester.widget<EditableText>(finder);
  TextEditingValue titleField(WidgetTester tester) =>
      input(tester, titleInput).controller.value;

  testWidgets('tạo đoạn văn từ thư viện trống, đổi tên, quay lại thấy thẻ', (
    tester,
  ) async {
    await open(tester);
    expect(fab, findsNothing);

    await tap(tester, find.text('Tạo bài nghe đầu tiên'));
    expect(option('Đoạn văn'), findsOneWidget);
    expect(
      option('Một người đọc. Gõ tay hoặc import .txt, .docx'),
      findsOneWidget,
    );
    expect(option('Hội thoại'), findsOneWidget);
    expect(
      option('2–4 nhân vật. Thêm từng lượt hoặc import Excel'),
      findsOneWidget,
    );

    await tap(tester, option('Đoạn văn'));
    expect(find.text('Soạn đoạn văn'), findsOneWidget);
    final now = DateTime.now();
    final date =
        '${'${now.day}'.padLeft(2, '0')}/${'${now.month}'.padLeft(2, '0')}';
    final title = 'Bài nghe $date – 1';
    expect(titleField(tester).text, title);
    // Con trỏ ở khung soạn; chạm vào tiêu đề thì chọn sẵn để gõ đè.
    expect(input(tester, bodyInput).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await tap(tester, titleInput);
    expect(
      titleField(tester).selection,
      TextSelection(baseOffset: 0, extentOffset: title.length),
    );

    tester.testTextInput.enterText('Chợ sáng');
    await settle(tester);
    await tap(tester, find.byType(BackButton));

    expect(titles(tester), ['Chợ sáng']);
    expect(find.text('Đoạn văn · 0 từ · ~0:00'), findsOneWidget);
    expect(find.text('Chưa tạo audio'), findsOneWidget);
    expect(find.text('Sửa vừa xong'), findsOneWidget);
    expect(find.text('1 bài nghe'), findsOneWidget);
  });

  Future<void> openWithFile(WidgetTester tester, PickImportFile pick) async {
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        pickPassageFileProvider.overrideWithValue(
          () async => writeImportFile('My name is Tom.', name: 'Unit 5.txt'),
        ),
        pickDialogueFileProvider.overrideWithValue(pick),
      ],
    );
    addTearDown(db.close);
    await settle(tester);
  }

  testWidgets('bắt đầu từ file .docx / .txt: mở đoạn văn mới có sẵn chữ', (
    tester,
  ) async {
    await openWithFile(tester, () async => null);
    await tap(tester, find.text('Tạo bài nghe đầu tiên'));
    expect(option('hoặc bắt đầu từ file'), findsOneWidget);
    await tester.tap(option('.docx / .txt'));
    await waitForImport(tester, find.text('Soạn đoạn văn'));
    await settle(tester);
    expect(input(tester, bodyInput).controller.text, 'My name is Tom.');
    await tap(tester, find.byType(BackButton));
    expect(titles(tester), ['Unit 5']);
  });

  testWidgets(
    'bắt đầu từ file .xlsx / .csv: xem trước, huỷ thì không tạo bài',
    (tester) async {
      await openWithFile(
        tester,
        () async => writeImportFile('Tom,Hi.\nAnn,Bye.', name: 'Unit 6.csv'),
      );
      final preview = find.text('Xem trước import');
      Future<void> start() async {
        await tap(tester, find.text('Tạo bài nghe đầu tiên'));
        await tester.tap(option('.xlsx / .csv'));
        await waitForImport(tester, preview);
        await settle(tester);
      }

      await start();
      await tap(tester, find.text('Huỷ'));
      expect(preview, findsNothing);
      expect(find.text('Chưa có bài nghe nào'), findsOneWidget);

      await start();
      await tap(tester, find.text('Import 2 lượt'));
      expect(find.text('Soạn hội thoại'), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      expect(titles(tester), ['Unit 6']);
      expect(find.text('Hội thoại · 2 nhân vật · ~0:01'), findsOneWidget);
    },
  );

  testWidgets('bắt đầu từ file: huỷ chọn thì thôi, file hỏng thì báo lỗi', (
    tester,
  ) async {
    ImportFile? file;
    await openWithFile(tester, () async => file);
    await tap(tester, find.text('Tạo bài nghe đầu tiên'));
    await tap(tester, option('.xlsx / .csv'));
    expect(find.byType(SnackBar), findsNothing);
    file = writeImportFile('PK', name: 'a.xlsx');
    await tap(tester, find.text('Tạo bài nghe đầu tiên'));
    await tester.tap(option('.xlsx / .csv'));
    await waitForImport(tester, find.text('Không đọc được file này'));
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
  });

  testWidgets('tạo hội thoại bằng nút ＋, bỏ bộ lọc đang che thẻ mới', (
    tester,
  ) async {
    await add(tester, 'Unit 5');
    await open(tester);
    await tap(tester, chip('Đoạn văn'));
    await tester.enterText(find.byType(SearchBar), 'unit');
    await settle(tester);

    await tap(tester, fab);
    await tap(tester, option('Hội thoại'));
    expect(find.text('Soạn hội thoại'), findsOneWidget);
    expect(titleField(tester).selection.isCollapsed, isFalse);
    expect(tester.testTextInput.isVisible, isTrue);
    await tap(tester, find.byType(BackButton));

    expect(titles(tester), [startsWith('Bài nghe '), 'Unit 5']);
    expect(find.text('Hội thoại · 2 nhân vật · ~0:00'), findsOneWidget);
    expect(
      tester.widget<SearchBar>(find.byType(SearchBar)).controller!.text,
      isEmpty,
    );
    final all = await runDb(tester, () => db.select(db.projects).get());
    expect(all.last.type, ProjectType.dialogue);
  });

  testWidgets('đóng bảng chọn loại thì không tạo bài', (tester) async {
    await open(tester);
    await tap(tester, find.text('Tạo bài nghe đầu tiên'));
    await tap(tester, find.byTooltip('Đóng'));

    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
    expect(await runDb(tester, () => db.select(db.projects).get()), isEmpty);
  });

  testWidgets('tiêu đề xoá trống thì báo lỗi và giữ tên cũ', (tester) async {
    await add(tester, 'Unit 5');
    await open(tester);
    await tap(tester, find.text('Unit 5'));
    expect(titleField(tester).selection.isCollapsed, isTrue);
    expect(tester.testTextInput.isVisible, isFalse);

    // Xoá lùi từng chữ.
    for (final text in ['Un', 'U', '']) {
      await tester.enterText(titleInput, text);
      await settle(tester);
    }
    expect(find.text('Tiêu đề không được để trống'), findsOneWidget);
    await tap(tester, find.byType(BackButton));

    expect(titles(tester), ['Unit 5']);
  });

  testWidgets('tìm theo tiêu đề, không phân biệt hoa thường', (tester) async {
    for (final title in ['Unit 5 – Hotel', 'UNIT 5 đọc', 'Đồng hồ']) {
      await add(tester, title);
    }
    await open(tester);
    expect(titles(tester), hasLength(3));

    await tester.enterText(find.byType(SearchBar), 'unit 5');
    await settle(tester);
    expect(titles(tester), ['UNIT 5 đọc', 'Unit 5 – Hotel']);
    expect(find.text('2 bài nghe'), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'đồng');
    await settle(tester);
    expect(titles(tester), ['Đồng hồ']);

    await tester.enterText(find.byType(SearchBar), 'không có');
    await settle(tester);
    expect(titles(tester), isEmpty);
    expect(find.text('Không có bài nghe nào khớp'), findsOneWidget);
    expect(fab, findsOneWidget);

    await tap(tester, find.byTooltip('Xoá từ khoá'));
    expect(titles(tester), hasLength(3));
  });

  testWidgets('chip lọc theo loại', (tester) async {
    await add(tester, 'Hotel', type: ProjectType.dialogue);
    await add(tester, 'Farm');
    await open(tester);

    await tap(tester, chip('Hội thoại'));
    expect(titles(tester), ['Hotel']);
    await tap(tester, chip('Đoạn văn'));
    expect(titles(tester), ['Farm']);
    await tap(tester, chip('Tất cả'));
    expect(titles(tester), ['Farm', 'Hotel']);
  });

  testWidgets('sắp xếp theo mới sửa, tên và mới tạo', (tester) async {
    final old = await add(tester, 'Đồng hồ', at: DateTime(2025, 12, 12));
    await add(tester, 'Chợ sáng', at: DateTime(2025, 12, 14));
    await add(tester, 'Em bé', at: DateTime(2025, 12, 13));
    // Sửa lượt thoại cũng là sửa bài.
    await runDb(
      tester,
      () => SegmentRepository(
        db,
        clock: () => DateTime(2025, 12, 15),
      ).create(projectId: old.id, content: 'It is nine.'),
    );
    await open(tester);
    expect(titles(tester), ['Đồng hồ', 'Chợ sáng', 'Em bé']);
    expect(find.text('Sửa 15/12/2025'), findsOneWidget);

    await tap(tester, find.text('Mới sửa'));
    await tap(tester, find.text('Tên A–Z'));
    expect(titles(tester), ['Chợ sáng', 'Đồng hồ', 'Em bé']);
    await tap(tester, find.text('Tên A–Z'));
    await tap(tester, find.text('Mới tạo'));
    expect(titles(tester), ['Chợ sáng', 'Em bé', 'Đồng hồ']);
  });

  testWidgets('thẻ hiện số liệu của bài và đổi theo dữ liệu', (tester) async {
    final hotel = await add(tester, 'Hotel', type: ProjectType.dialogue);
    await open(tester);
    // Từng việc một: stream của màn hình đọc lại DB trên đồng hồ giả sau mỗi
    // lần ghi, ghi tiếp ngay trong cùng `runDb` sẽ treo.
    for (final change in [
      () => CharacterRepository(db).create(projectId: hotel.id, name: 'Guest'),
      () => CharacterRepository(db).create(projectId: hotel.id, name: 'Clerk'),
      () =>
          SegmentRepository(db)
              .create(projectId: hotel.id, content: 'word ' * 85),
    ]) {
      await runDb(tester, change);
      await settle(tester);
    }

    expect(find.text('Hội thoại · 2 nhân vật · ~0:34'), findsOneWidget);
  });

  testWidgets('nhãn thời gian được tính lại mỗi phút', (tester) async {
    await add(tester, 'Hotel');
    await open(tester);
    var ticks = 0;
    ProviderScope.containerOf(tester.element(fab))
        .listen(minuteTickProvider, (_, _) => ticks++);

    await tester.pump(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(ticks, 2);
  });

  testWidgets('200 bài chỉ dựng phần đang thấy và cuộn được tới cuối', (
    tester,
  ) async {
    await runDb(
      tester,
      () => db.batch(
        (batch) => batch.insertAll(db.projects, [
          for (var i = 1; i <= 200; i++)
            ProjectsCompanion.insert(
              id: Value(i),
              title: 'Bài $i',
              type: ProjectType.passage,
              accent: ProjectAccent.us,
              createdAt: DateTime(2025),
              updatedAt: DateTime(2025),
            ),
        ]),
      ),
    );
    await open(tester);
    expect(find.text('200 bài nghe'), findsOneWidget);
    expect(titles(tester).first, 'Bài 200');
    expect(titles(tester).length, lessThan(20));

    await tester.scrollUntilVisible(
      find.text('Bài 1'),
      1500,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await settle(tester);
    expect(titles(tester).length, lessThan(20));
    // Nút ＋ không che thẻ cuối.
    expect(
      tester.getRect(find.byType(ProjectCard).last).bottom,
      lessThanOrEqualTo(tester.getRect(fab).top),
    );
  });

  testWidgets('đọc DB lỗi thì có nút thử lại', (tester) async {
    final broken = openTestDatabase();
    await runDb(tester, () => broken.customStatement('DROP TABLE projects'));
    final databases = [broken, db].iterator;
    await pumpApp(
      tester,
      databaseOverrides: [
        appDatabaseProvider.overrideWith((ref) {
          databases.moveNext();
          final opened = databases.current;
          ref.onDispose(opened.close);
          return opened;
        }),
      ],
    );
    await settle(tester);
    expect(find.text('Không mở được thư viện'), findsOneWidget);
    expect(find.textContaining('no such table'), findsNothing);
    expect(fab, findsNothing);

    await tap(tester, find.text('Thử lại'));
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
  });

  testWidgets('tạo bài lỗi thì báo và ở lại Thư viện', (tester) async {
    await add(tester, 'Hotel');
    await open(tester);
    await runDb(
      tester,
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE INSERT ON projects '
        "BEGIN SELECT RAISE(ABORT, 'đầy'); END",
      ),
    );

    await tap(tester, fab);
    await tap(tester, option('Đoạn văn'));

    expect(find.text('Không tạo được bài nghe, thử lại'), findsOneWidget);
    expect(titles(tester), ['Hotel']);
  });

  testWidgets('trạng thái audio có nhãn riêng', (tester) async {
    final project = await add(tester, 'Hotel');
    await runDb(tester, db.close);
    final played = <AudioStatus>[];
    for (final (status, label) in [
      (AudioStatus.notCreated, 'Chưa tạo audio'),
      (AudioStatus.ready, 'Đã tạo'),
      (AudioStatus.stale, 'Cần tạo lại'),
    ]) {
      await pumpWithTheme(
        tester,
        ProjectCard(
          summary: ProjectSummary(
            project: project,
            characterCount: 0,
            wordCount: 0,
            audioStatus: status,
          ),
          now: DateTime.now(),
          onTap: () {},
          onPlay: () => played.add(status),
        ),
      );
      expect(find.text(label), findsOneWidget);
      final play = find.byTooltip('Nghe Hotel');
      if (play.evaluate().isNotEmpty) await tester.tap(play);
    }
    // Bản cần tạo lại vẫn nghe được.
    expect(played, [AudioStatus.ready, AudioStatus.stale]);
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn hẹp 320 dp, chữ gấp đôi, tên dài, nền ${brightness.name}: '
        'không tràn, đọc được', (tester) async {
      // Đủ cao để thanh điều hướng không đè lên dòng chữ khi đo tương phản.
      setScreen(tester, const Size(320, 760), textScale: 2);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await add(tester, _longTitle);
      await add(tester, _longTitle, type: ProjectType.dialogue);

      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await open(tester);
      await check();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await settle(tester);
      await check();
      await tap(tester, fab);
      await check();
      await tap(tester, find.byTooltip('Đóng'));
      await tap(tester, find.byType(ProjectCard).first);
      expect(find.text('Tiêu đề'), findsOneWidget);
      await check();
    });
  }
}
