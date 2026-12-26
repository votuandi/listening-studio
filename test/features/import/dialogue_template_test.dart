import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/device/share_sheet.dart';
import 'package:listening_studio/core/import/dialogue_import.dart';
import 'package:listening_studio/core/import/dialogue_template.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../support/import_files.dart';
import '../../support/layout_checks.dart';
import '../../support/patience.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;

  /// Tệp đưa cho share sheet, đọc lúc bảng mở; [closeSheet] đóng bảng.
  late List<({String path, String mimeType, List<int> bytes})> shared;
  late Future<void> Function() closeSheet;
  late PickImportFile pick;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    shared = [];
    closeSheet = () async {};
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 2400),
    double textScale = 1,
  }) async {
    late int projectId;
    await runDb(tester, () async {
      final project = await ProjectRepository(db).create(
        title: 'Hotel',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      projectId = project.id;
      for (final voice in ['v1', 'v2']) {
        await CharacterRepository(db)
            .create(projectId: projectId, voiceId: voice);
      }
    });
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        pickDialogueFileProvider.overrideWithValue(() => pick()),
        shareSheetProvider.overrideWithValue((path, {required mimeType}) {
          final bytes = File(path).readAsBytesSync();
          shared.add((path: path, mimeType: mimeType, bytes: bytes));
          return closeSheet();
        }),
      ],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(projectId)),
    );
    await settle(tester);
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Lựa chọn khác'));
    await settle(tester);
  }

  final item = find.text('Tải file mẫu');

  /// Tệp được tạo trong isolate và ghi ra đĩa thật nên đồng hồ giả không đủ.
  Future<void> waitUntil(WidgetTester tester, bool Function() done) async {
    final patience = Patience();
    while (!done() && !patience.isOver) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(done(), isTrue);
  }

  Future<void> download(WidgetTester tester) async {
    final before = shared.length;
    await openMenu(tester);
    await tester.tap(item);
    await waitUntil(tester, () => shared.length > before);
    await settle(tester);
  }

  bool leftover() => Directory(p.dirname(shared.last.path)).existsSync();

  testWidgets('⋮ → Tải file mẫu mở share sheet; file import lại đủ 6 lượt', (
    tester,
  ) async {
    await open(tester);
    await download(tester);
    expect(p.basename(shared.single.path), 'mau-hoi-thoai.xlsx');
    expect(shared.single.mimeType, xlsxMimeType);
    // Đóng bảng, dù có gửi hay không, thì không để lại tệp tạm hay thông báo.
    await waitUntil(tester, () => !leftover());
    expect(find.byType(SnackBar), findsNothing);

    pick = () async =>
        writeImportBytes(shared.single.bytes, name: 'mau-hoi-thoai.xlsx');
    await openMenu(tester);
    await tester.tap(find.text('Import Excel/CSV'));
    await waitForImport(tester, find.text('Xem trước import'));
    await settle(tester);
    expect(find.text('mau-hoi-thoai.xlsx · Hội thoại'), findsOneWidget);
    // Không phải chọn sheet.
    expect(find.text('Sheet'), findsNothing);
    await tester.tap(find.text('Import 6 lượt'));
    await settle(tester);
    expect(find.text('Đã import 6 lượt'), findsOneWidget);
    expect(find.byType(DialogueBubble), findsNWidgets(6));
    expect(find.widgetWithText(ActionChip, 'Receptionist'), findsWidgets);
  });

  testWidgets('màn xem trước import có mục Tải file mẫu', (tester) async {
    pick = () async => writeImportFile('Tom;Hi.\nAnn;Bye.', name: 'a.csv');
    await open(tester);
    await openMenu(tester);
    await tester.tap(find.text('Import Excel/CSV'));
    await waitForImport(tester, find.text('Xem trước import'));
    await settle(tester);
    await tester.tap(item);
    await waitUntil(tester, () => shared.isNotEmpty);
    await settle(tester);
    // Vẫn ở màn xem trước với dữ liệu đang chọn.
    expect(find.text('Import 2 lượt'), findsOneWidget);
  });

  testWidgets('bấm nhanh hai lần, hay bấm khi bảng đang mở: chỉ một bảng', (
    tester,
  ) async {
    final closed = Completer<void>();
    closeSheet = () => closed.future;
    pick = () async => writeImportFile('Tom;Hi.\nAnn;Bye.', name: 'a.csv');
    await open(tester);
    await openMenu(tester);
    await tester.tap(find.text('Import Excel/CSV'));
    await waitForImport(tester, find.text('Xem trước import'));
    await settle(tester);
    await tester.tap(item);
    await tester.tap(item);
    await waitUntil(tester, () => shared.isNotEmpty);
    await settle(tester);
    await tester.tap(item);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await settle(tester);
    expect(shared, hasLength(1));
    // App nhận tệp còn đang đọc.
    expect(leftover(), isTrue);

    closed.complete();
    await waitUntil(tester, () => !leftover());
    await settle(tester);
    await tester.tap(item);
    await waitUntil(tester, () => shared.length == 2);
  });

  testWidgets('không mở được share sheet: báo lỗi, dọn tệp, thử lại được', (
    tester,
  ) async {
    closeSheet = () async => throw const FileSystemException('full', '/x/y');
    await open(tester);
    final log = await captureLog(() async {
      await download(tester);
      await waitUntil(
        tester,
        () => find
            .text(
              'Không tạo được file mẫu. Hãy kiểm tra dung lượng trống rồi thử '
              'lại.',
            )
            .evaluate()
            .isNotEmpty,
      );
    });
    expect(log, ['Share failed: FileSystemException']);
    expect(leftover(), isFalse);

    closeSheet = () async {};
    await download(tester);
    expect(shared, hasLength(2));
  });

  testWidgets('hết chỗ khi ghi tệp: báo lỗi, không mở share sheet', (
    tester,
  ) async {
    await open(tester);
    await openMenu(tester);
    await IOOverrides.runWithIOOverrides(() async {
      await tester.tap(item);
      await waitUntil(
        tester,
        () => find
            .textContaining('Không tạo được file mẫu')
            .evaluate()
            .isNotEmpty,
      );
    }, _NoTemp());
    expect(shared, isEmpty);
  });

  testWidgets('màn 320 dp, chữ gấp đôi: mục ở màn xem trước không tràn', (
    tester,
  ) async {
    pick = () async => writeImportFile('Tom;Hi.\nAnn;Bye.', name: 'a.csv');
    await open(tester, size: const Size(320, 2400), textScale: 2);
    await openMenu(tester);
    await tester.tap(find.text('Import Excel/CSV'));
    await waitForImport(tester, find.text('Xem trước import'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ListTile).last).height, greaterThan(48));
    expect(item, findsOneWidget);
  });
}

final class _NoTemp extends IOOverrides {
  @override
  Directory getSystemTempDirectory() => Directory('/khong-co-thu-muc-nay');
}
