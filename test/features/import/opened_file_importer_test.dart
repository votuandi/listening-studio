import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/core/import/opened_files.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/docx.dart';
import '../../support/fakes.dart';
import '../../support/import_files.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late StreamController<ImportFile> opened;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    opened = StreamController();
    // `close` chỉ xong khi đã có nơi nghe, nên không chờ.
    addTearDown(() => unawaited(opened.close()));
  });

  final editor = find.text('Soạn đoạn văn');

  Future<void> open(WidgetTester tester, {bool onboarding = false}) async {
    await pumpApp(
      tester,
      preferences: onboarding ? FakeUiPreferences() : null,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [openedFilesProvider.overrideWithValue(opened.stream)],
    );
    await settle(tester);
  }

  Future<List<Project>> projects(WidgetTester tester) =>
      runDb(tester, () => db.select(db.projects).get());

  List<String> fields(WidgetTester tester) => [
    for (final field in tester.widgetList<EditableText>(
      find.byType(EditableText),
    ))
      field.controller.text,
  ];

  testWidgets('mở bài mới với nội dung file, tiêu đề theo tên file', (
    tester,
  ) async {
    await open(tester);
    opened.add(
      writeImportFile('My name is Tom.\r\nBye.', name: 'Unit 5 – Farm.txt'),
    );
    await waitForImport(tester, editor);
    await settle(tester);
    expect(fields(tester), ['Unit 5 – Farm', 'My name is Tom.\nBye.']);
    final project = (await projects(tester)).single;
    expect(project.title, 'Unit 5 – Farm');
    expect(project.type, ProjectType.passage);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('Unit 5 – Farm'), findsOneWidget);
  });

  testWidgets('file làm app khởi động lần đầu: mở bài, quay lại giới thiệu', (
    tester,
  ) async {
    opened.add(writeImportFile('Hello there.'));
    await open(tester, onboarding: true);
    await waitForImport(tester, editor);
    await settle(tester);
    expect(fields(tester), ['unit5', 'Hello there.']);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('Bỏ qua'), findsOneWidget);
  });

  testWidgets('đang soạn bài khác: bài đó giữ nguyên, quay lại vẫn còn', (
    tester,
  ) async {
    await open(tester);
    opened.add(writeImportFile('First.', name: 'one.txt'));
    await waitForImport(tester, editor);
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, 'First, edited.');
    opened.add(writeImportFile('Second.', name: 'two.txt'));
    await waitForImport(tester, find.text('Second.'));
    await settle(tester);
    expect(fields(tester), ['two', 'Second.']);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(fields(tester), ['one', 'First, edited.']);
  });

  testWidgets('file quá dài hoặc không đọc được: báo lỗi, không tạo bài', (
    tester,
  ) async {
    await open(tester);
    opened.add(writeImportFile('word ' * 5001));
    await waitForImport(
      tester,
      find.text(
        'File có 5.001 từ, mỗi bài tối đa 5.000 từ. Hãy chia thành nhiều file.',
      ),
    );
    opened.addError(const ImportException(ImportFailure.unreadable));
    await waitForImport(tester, find.text('Không đọc được file này'));
    expect(await projects(tester), isEmpty);
  });

  testWidgets('mở .docx thành bài mới; file có mật khẩu thì mở hộp thoại', (
    tester,
  ) async {
    await open(tester);
    opened.add(copyImportFixture('word_password.docx'));
    await waitForImport(
      tester,
      find.text('File này được đặt mật khẩu. Hãy bỏ mật khẩu rồi thử lại.'),
    );
    await settle(tester);
    expect(find.text('Không đọc được file này'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await settle(tester);
    expect(await projects(tester), isEmpty);

    opened.add(copyImportFixture('word_image.docx'));
    await waitForImport(tester, editor);
    await settle(tester);
    expect(fields(tester), [
      'word_image',
      'This is my school.\n\nIt is near the park.',
    ]);
  });

  testWidgets('mở .doc, .xls khi đang soạn: hướng dẫn, bài đó giữ nguyên', (
    tester,
  ) async {
    await open(tester);
    opened.add(writeImportFile('First.', name: 'one.txt'));
    await waitForImport(tester, editor);
    await settle(tester);
    final log = await captureLog(() async {
      for (final (file, title, guide) in [
        (
          // App khác gửi không kèm đuôi.
          writeImportBytes(ole('WordDocument'), name: 'de-thi'),
          'Chưa hỗ trợ file .doc',
          'Chuyển file .doc sang .docx',
        ),
        (
          writeImportBytes(ole('Workbook'), name: 'de-thi.xls'),
          'Chưa hỗ trợ file .xls',
          'Chuyển file .xls sang .xlsx hoặc .csv',
        ),
      ]) {
        opened.add(file);
        await waitForImport(tester, find.text(title));
        await settle(tester);
        await tester.tap(find.text('Xem hướng dẫn'));
        await settle(tester);
        expect(find.text(guide), findsOneWidget);
        await tester.tap(find.byTooltip('Đóng'));
        await settle(tester);
      }
    });
    expect(log, [
      'Import failed (openedFile): ImportException(unsupportedDoc)',
      'Import failed (openedFile): ImportException(unsupportedXls)',
    ]);
    expect(fields(tester), ['one', 'First.']);
    expect(await projects(tester), hasLength(1));
  });

  testWidgets('mở .xlsx, .csv: qua màn xem trước rồi mới tạo hội thoại', (
    tester,
  ) async {
    await open(tester);
    final preview = find.text('Xem trước import');
    opened.add(copyImportFixture('excel_hotel.xlsx'));
    await waitForImport(tester, preview);
    await settle(tester);
    expect(await projects(tester), isEmpty);
    await tester.tap(find.text('Huỷ'));
    await settle(tester);
    expect(preview, findsNothing);
    expect(await projects(tester), isEmpty);

    opened.add(copyImportFixture('excel_hotel.xlsx'));
    await waitForImport(tester, preview);
    await settle(tester);
    await tester.tap(find.text('Import 24 lượt'));
    await settle(tester);
    expect(find.text('Soạn hội thoại'), findsOneWidget);
    expect(fields(tester).first, 'excel_hotel');
    expect(find.text('24 lượt'), findsOneWidget);
    final project = (await projects(tester)).single;
    expect(
      (project.title, project.type),
      ('excel_hotel', ProjectType.dialogue),
    );

    // Đang soạn bài khác: bài đó không đổi.
    opened.add(writeImportFile('Tom;Hi, all.', name: 'Unit 6.csv'));
    await waitForImport(tester, preview);
    await settle(tester);
    await tester.tap(find.text('Import 1 lượt'));
    await settle(tester);
    expect(find.text('1 lượt'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('24 lượt'), findsOneWidget);
  });

  testWidgets('không lưu được hội thoại mới: ở lại màn xem trước, log không có '
      'nội dung', (tester) async {
    await open(tester);
    await runDb(tester, () => db.customStatement('DROP TABLE segments'));
    opened.add(writeImportFile('Bí mật,Hi.', name: 'de-thi.csv'));
    final submit = find.text('Import 1 lượt');
    await waitForImport(tester, submit);
    await settle(tester);
    final log = await captureLog(() async {
      await tester.tap(submit);
      await waitForImport(tester, find.byType(SnackBar));
    });
    expect(log, ['Import failed (openedFile): SqliteException']);
    await settle(tester);
    expect(submit, findsOneWidget);
    expect(await projects(tester), isEmpty);
  });

  testWidgets('không lưu được bài mới: báo lỗi, log không có nội dung', (
    tester,
  ) async {
    await open(tester);
    await runDb(tester, () => db.customStatement('DROP TABLE segments'));
    final log = await captureLog(() async {
      opened.add(writeImportFile('Bí mật.', name: 'de-thi.txt'));
      await waitForImport(tester, find.byType(SnackBar));
    });
    expect(log, ['Import failed (openedFile): SqliteException']);
    expect(await projects(tester), isEmpty);
  });

  testWidgets('lấy hết hàng đợi của native, lúc mở app và khi có file mới', (
    tester,
  ) async {
    const channel = MethodChannel('listening_studio/opened_files');
    final messenger = tester.binding.defaultBinaryMessenger;
    final queue = <ImportFile?>[writeImportFile('A.', name: 'a.txt')];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'take');
      expect(call.arguments, maxOfficeFileBytes);
      if (queue.isEmpty) return null;
      final file = queue.removeAt(0);
      if (file == null) throw PlatformException(code: 'unreadable');
      return {'name': file.name, 'path': file.path};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await waitForImport(tester, find.text('A.'));

    // Một file hỏng không chặn file sau nó.
    queue.addAll([null, writeImportFile('B.', name: 'b.txt')]);
    unawaited(
      messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('opened')),
        (_) {},
      ),
    );
    await waitForImport(tester, find.text('B.'));
    expect([for (final p in await projects(tester)) p.title], ['a', 'b']);
  });
}
