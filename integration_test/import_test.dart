import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../test/support/docx.dart';
import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

/// Trình chọn tệp và "Mở bằng" là màn hình của hệ điều hành, test không bấm
/// được nên thay ở ranh giới; phần sau đó chạy thật trên máy.
void main() {
  initIntegrationTest();

  testWidgets(
    'mở file từ app khác thành bài mới, import thêm file khác, mở lại còn đủ',
    (tester) async {
      await useDatabaseFile();
      final opened = StreamController<ImportFile>();
      addTearDown(() => unawaited(opened.close()));
      final temp = await getTemporaryDirectory();

      Future<ImportFile> write(String name, List<int> bytes) async {
        final file = File('${temp.path}/import_test_$name');
        await file.writeAsBytes(bytes);
        return ImportFile(path: file.path, name: name);
      }

      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final body = find.byType(EditableText).last;
      String text() => tester.widget<EditableText>(body).controller.text;

      // UTF-16 LE có BOM, như Notepad lưu dạng "Unicode".
      const greeting = 'Chào Tom.\r\n\r\nIt’s £2.50.';
      final picked = await write('unit6.txt', [
        0xFF,
        0xFE,
        for (final unit in greeting.codeUnits) ...[unit & 0xFF, unit >> 8],
      ]);
      var nextPick = picked;
      await openApp(
        tester,
        openConnection: openDatabaseFile,
        openedFiles: opened.stream,
        pickFile: () async => nextPick,
      );
      opened.add(await write('Unit 5.txt', utf8.encode('My name is Tom.')));
      await waitFor(tester, find.text('Soạn đoạn văn'));
      await tester.pumpAndSettle();
      expect(find.text('Unit 5'), findsOneWidget);
      expect(text(), 'My name is Tom.');

      await tap(find.byTooltip('Lựa chọn khác'));
      await tap(find.text('Import file'));
      await tap(find.text('Chèn vào cuối'));
      const both = 'My name is Tom.\n\nChào Tom.\n\nIt’s £2.50.';
      expect(text(), both);
      expect(find.text('3 đoạn · 3 câu'), findsOneWidget);
      expect(File(picked.path).existsSync(), isFalse);
      await waitFor(tester, find.text('Đã tự lưu'));

      // .docx có danh sách đánh số và bảng, rồi một tệp .docx hỏng.
      nextPick = await write(
        'unit7.docx',
        docx(
          '${p('Where is Tom?', properties: '<w:numPr><w:numId w:val="1"/></w:numPr>')}'
          '<w:tbl><w:tr><w:tc>${p('Day')}</w:tc><w:tc>${p('Lesson')}</w:tc>'
          '</w:tr></w:tbl>',
          numbering:
              '<w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0">'
              '<w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/></w:lvl>'
              '</w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="0"/>'
              '</w:num>',
        ),
      );
      await tap(find.byTooltip('Lựa chọn khác'));
      await tap(find.text('Import file'));
      await tap(find.text('Thay thế nội dung'));
      const word = '1. Where is Tom?\n\nDay\nLesson';
      expect(text(), word);
      nextPick = await write('hong.docx', utf8.encode('PK'));
      await tap(find.byTooltip('Lựa chọn khác'));
      await tap(find.text('Import file'));
      await waitFor(tester, find.text('Không đọc được file này'));
      expect(text(), word);

      // .doc cũ từ trình chọn tệp, .xls cũ từ app khác.
      nextPick = await write('cu.doc', ole('WordDocument'));
      await tap(find.byTooltip('Lựa chọn khác'));
      await tap(find.text('Import file'));
      await waitFor(tester, find.text('Chưa hỗ trợ file .doc'));
      await tap(find.text('Xem hướng dẫn'));
      expect(find.text('Chuyển file .doc sang .docx'), findsOneWidget);
      await tap(find.byTooltip('Đóng'));
      opened.add(await write('cu.xls', ole('Workbook')));
      await waitFor(tester, find.text('Chưa hỗ trợ file .xls'));
      await tap(find.text('Đóng'));
      expect(text(), word);
      await waitFor(tester, find.text('Đã tự lưu'));

      await closeApp(tester);
      await openApp(tester, openConnection: openDatabaseFile);
      await tap(find.text('Unit 5'));
      await waitFor(tester, find.textContaining('2 đoạn'));
      expect(text(), word);
      await closeApp(tester);
    },
  );
}
