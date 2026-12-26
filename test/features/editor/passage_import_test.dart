import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/core/import/passage_import.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/docx.dart';
import '../../support/import_files.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late PickImportFile pick;

  setUp(() {
    db = openTestDatabase();
    segments = SegmentRepository(db);
    addTearDown(db.close);
  });

  final body = find.byType(EditableText, skipOffstage: false).last;
  final dialog = find.text('Bài đang có nội dung');

  String text(WidgetTester tester) =>
      tester.widget<EditableText>(body).controller.text;

  Future<int> open(WidgetTester tester, String content) async {
    final project = await runDb(
      tester,
      () => segments.createPassage(
        title: 'Farm',
        accent: ProjectAccent.us,
        text: content,
      ),
    );
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [pickPassageFileProvider.overrideWithValue(() => pick())],
    );
    await settle(tester);
    await tester.tap(find.text('Farm'));
    await settle(tester);
    return project.id;
  }

  Future<void> import(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Lựa chọn khác'));
    await settle(tester);
    await tester.tap(find.text('Import file'));
    await settle(tester);
  }

  testWidgets('bài trống: đưa thẳng nội dung vào, báo số từ và tự lưu', (
    tester,
  ) async {
    pick = () async => writeImportFile('My name is Tom.\r\n\r\nBye.');
    final id = await open(tester, ' \n');
    await import(tester);
    await waitForImport(tester, find.text('Đã import 5 từ'));
    expect(dialog, findsNothing);
    expect(text(tester), 'My name is Tom.\n\nBye.');
    expect(find.text('2 đoạn · 2 câu'), findsOneWidget);
    await settle(tester);
    expect(
      await runDb(tester, () => segments.readPassage(id)),
      'My name is Tom.\n\nBye.',
    );
  });

  testWidgets('Chèn vào cuối: nằm sau đúng một dòng trống, hoàn tác được', (
    tester,
  ) async {
    pick = () async => writeImportFile('New one.');
    await open(tester, 'Old text.\n\n\n');
    await import(tester);
    await waitForImport(tester, dialog);
    expect(
      find.text('File unit5.txt có 2 từ. Bạn muốn đưa vào thế nào?'),
      findsOneWidget,
    );
    expect(text(tester), 'Old text.\n\n\n');
    await tester.tap(find.text('Chèn vào cuối'));
    await settle(tester);
    expect(text(tester), 'Old text.\n\nNew one.');
    expect(find.text('Đã import 2 từ'), findsOneWidget);

    await tester.tap(find.byTooltip('Hoàn tác'));
    await settle(tester);
    expect(text(tester), 'Old text.\n\n\n');
  });

  testWidgets('Thay thế: chỉ còn nội dung file, hoàn tác lấy lại chữ cũ', (
    tester,
  ) async {
    pick = () async => writeImportFile('New one.');
    await open(tester, 'Old text.');
    await import(tester);
    await waitForImport(tester, dialog);
    await tester.tap(find.text('Thay thế nội dung'));
    await settle(tester);
    expect(text(tester), 'New one.');
    await tester.tap(find.byTooltip('Hoàn tác'));
    await settle(tester);
    expect(text(tester), 'Old text.');
  });

  for (final (name, dismiss) in [
    ('Huỷ', (WidgetTester t) => t.tap(find.text('Huỷ'))),
    ('nút Back', (WidgetTester t) => t.binding.handlePopRoute()),
  ]) {
    testWidgets('$name ở hộp thoại: chữ cũ giữ nguyên', (tester) async {
      pick = () async => writeImportFile('New one.');
      await open(tester, 'Old text.');
      await import(tester);
      await waitForImport(tester, dialog);
      await dismiss(tester);
      await settle(tester);
      expect(dialog, findsNothing);
      expect(text(tester), 'Old text.');
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Soạn đoạn văn'), findsOneWidget);
    });
  }

  testWidgets('đang chọn thì khoá mục Import, huỷ chọn thì như cũ', (
    tester,
  ) async {
    final picked = Completer<ImportFile?>();
    var calls = 0;
    pick = () {
      calls++;
      return picked.future;
    };
    await open(tester, 'Old text.');
    await import(tester);
    expect(find.text('Đang đọc file…'), findsOneWidget);
    await import(tester);
    expect(calls, 1);
    await tester.binding.handlePopRoute();
    picked.complete(null);
    await settle(tester);
    expect(find.text('Đã tự lưu'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(text(tester), 'Old text.');
  });

  for (final (name, content, message) in [
    (
      'quá 1 MB',
      'a' * (maxTextFileBytes + 1),
      'File lớn hơn 1 MB nên không import được. Hãy chia thành file nhỏ hơn.',
    ),
    (
      'quá 5.000 từ',
      'word ' * 5001,
      'File có 5.001 từ, mỗi bài tối đa 5.000 từ. Hãy chia thành nhiều file.',
    ),
    ('trống', ' \n', 'File này không có chữ nào'),
    ('nhị phân', '\x00\x01\x02' * 9, 'Không đọc được file này'),
  ]) {
    testWidgets('file $name: báo lỗi, chữ cũ giữ nguyên', (tester) async {
      pick = () async => writeImportFile(content);
      await open(tester, 'Old text.');
      await import(tester);
      await waitForImport(tester, find.text(message));
      expect(dialog, findsNothing);
      expect(text(tester), 'Old text.');
      // Chọn lại được file khác.
      await settle(tester);
      pick = () async => writeImportFile('New one.');
      await import(tester);
      await waitForImport(tester, dialog);
    });
  }

  testWidgets('.docx có bảng: mỗi ô một dòng, lưu lại đủ', (tester) async {
    pick = () async => copyImportFixture('word_table.docx');
    final id = await open(tester, '');
    await import(tester);
    await waitForImport(tester, find.text('Đã import 16 từ'));
    const expected =
        'Look at the timetable.\n\n'
        'Day\nLesson\nMonday\nEnglish\nTuesday\nMaths and art\n\n'
        'Now answer the questions.';
    expect(text(tester), expected);
    await settle(tester);
    expect(await runDb(tester, () => segments.readPassage(id)), expected);
  });

  testWidgets('.docx có mật khẩu: hộp thoại chỉ cách sửa, chữ cũ giữ nguyên', (
    tester,
  ) async {
    pick = () async => copyImportFixture('word_password.docx');
    await open(tester, 'Old text.');
    setScreen(tester, const Size(320, 568), textScale: 2);
    await import(tester);
    await waitForImport(
      tester,
      find.text('File này được đặt mật khẩu. Hãy bỏ mật khẩu rồi thử lại.'),
    );
    await settle(tester);
    expect(find.text('Không đọc được file này'), findsOneWidget);
    await tester.ensureVisible(find.text('Đóng'));
    await settle(tester);
    await tester.tap(find.text('Đóng'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(text(tester), 'Old text.');
    expect(tester.takeException(), isNull);
  });

  for (final (name, bytes, title, message, guide, steps) in [
    (
      'de-thi.doc',
      ole('WordDocument'),
      'Chưa hỗ trợ file .doc',
      'Định dạng .doc cũ chưa được hỗ trợ. Mở file trong Word/WPS → Lưu thành '
          '→ .docx rồi import lại.',
      'Chuyển file .doc sang .docx',
      [
        'Mở file trong Word hoặc WPS.',
        'Chọn Tệp → Lưu thành (File → Save As).',
        'Chọn loại tệp .docx, bấm Lưu rồi import lại file mới.',
      ],
    ),
    (
      'DIEM.XLS',
      ole('Workbook'),
      'Chưa hỗ trợ file .xls',
      'Định dạng .xls cũ chưa được hỗ trợ. Mở file trong Excel/WPS → Lưu thành '
          '→ .xlsx hoặc .csv rồi import lại.',
      'Chuyển file .xls sang .xlsx hoặc .csv',
      [
        'Mở file trong Excel hoặc WPS.',
        'Chọn Tệp → Lưu thành (File → Save As).',
        'Chọn loại tệp .xlsx hoặc .csv, bấm Lưu rồi import lại file mới.',
      ],
    ),
  ]) {
    testWidgets('$name: giải thích, mở hướng dẫn 3 bước, chữ cũ giữ nguyên', (
      tester,
    ) async {
      pick = () async => writeImportBytes(bytes, name: name);
      final id = await open(tester, 'Old text.');
      setScreen(tester, const Size(320, 568), textScale: 2);
      await import(tester);
      await waitForImport(tester, find.text(message));
      expect(find.text(title), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      await tester.ensureVisible(find.text('Xem hướng dẫn'));
      await settle(tester);
      await tester.tap(find.text('Xem hướng dẫn'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(guide), findsOneWidget);
      for (final (i, step) in steps.indexed) {
        expect(find.text('${i + 1}'), findsOneWidget);
        await tester.ensureVisible(find.text(step));
        await settle(tester);
      }
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Đóng'));
      await settle(tester);
      expect(find.text(guide), findsNothing);
      expect(text(tester), 'Old text.');
      expect(await runDb(tester, () => segments.readPassage(id)), 'Old text.');

      // Chọn lại được file khác.
      pick = () async => writeImportFile('New one.');
      await import(tester);
      await waitForImport(tester, dialog);
    });
  }

  testWidgets('hộp thoại .doc: nút Đóng không mở hướng dẫn', (tester) async {
    pick = () async => copyImportFixture('word97_renamed.docx');
    await open(tester, 'Old text.');
    await import(tester);
    await waitForImport(tester, find.text('Chưa hỗ trợ file .doc'));
    await settle(tester);
    await tester.tap(find.text('Đóng'));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Chuyển file .doc sang .docx'), findsNothing);
    expect(text(tester), 'Old text.');
  });

  testWidgets('mỗi lỗi ghi một dòng log, không có tên hay nội dung file', (
    tester,
  ) async {
    await open(tester, 'Old text.');
    final log = await captureLog(() async {
      for (final (file, message) in [
        (
          writeImportBytes(ole('WordDocument'), name: 'de-thi.doc'),
          'Chưa hỗ trợ file .doc',
        ),
        (
          writeImportFile('bí mật ' * 2501, name: 'de-thi.txt'),
          'File có 5.002 từ, mỗi bài tối đa 5.000 từ. Hãy chia thành nhiều file.',
        ),
      ]) {
        pick = () async => file;
        await import(tester);
        await waitForImport(tester, find.text(message));
        await settle(tester);
        if (find.text('Đóng').evaluate().isNotEmpty) {
          await tester.tap(find.text('Đóng'));
          await settle(tester);
        }
      }
    });
    expect(log, [
      'Import failed (picker): ImportException(unsupportedDoc)',
      'Import failed (picker): ImportException(tooLong)',
    ]);
  });

  testWidgets('.docx hỏng: báo lỗi, chữ cũ giữ nguyên', (tester) async {
    pick = () async => writeImportFile('PK hỏng', name: 'unit7.docx');
    await open(tester, 'Old text.');
    await import(tester);
    await waitForImport(tester, find.text('Không đọc được file này'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(text(tester), 'Old text.');
  });

  testWidgets('không lấy được file từ hệ thống thì báo lỗi', (tester) async {
    pick = () => throw const ImportException(ImportFailure.unreadable);
    await open(tester, 'Old text.');
    await import(tester);
    expect(find.text('Không đọc được file này'), findsOneWidget);
  });

  testWidgets('rời màn khi đang đọc file thì không lỗi', (tester) async {
    final picked = Completer<ImportFile?>();
    pick = () => picked.future;
    await open(tester, 'Old text.');
    await import(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    picked.complete(writeImportFile('New one.'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await settle(tester);
    expect(dialog, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hộp thoại vừa màn hẹp, cỡ chữ lớn, tên file dài', (
    tester,
  ) async {
    pick = () async => writeImportFile('Hi.', name: '${'de-thi-' * 20}.txt');
    await open(tester, 'Old text.');
    setScreen(tester, const Size(320, 568), textScale: 2);
    await import(tester);
    await waitForImport(tester, dialog);
    await tester.ensureVisible(find.text('Huỷ'));
    await settle(tester);
    await tester.tap(find.text('Huỷ'));
    await settle(tester);
    expect(dialog, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
