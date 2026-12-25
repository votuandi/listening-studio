import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/passage_import.dart';

import '../../support/docx.dart';

void main() {
  late Directory directory;

  setUp(() => directory = Directory.systemTemp.createTempSync('import'));
  tearDown(() => directory.deleteSync(recursive: true));

  ImportFile write(List<int> bytes, [String name = 'unit5.txt']) {
    final file = File('${directory.path}/$name')..writeAsBytesSync(bytes);
    return ImportFile(path: file.path, name: name);
  }

  Matcher failsWith(ImportFailure failure, {int? words}) => throwsA(
    isA<ImportException>()
        .having((e) => e.failure, 'failure', failure)
        .having((e) => e.wordCount, 'wordCount', words),
  );

  test('trả về chữ, số từ và xoá bản sao tạm', () async {
    final file = write('My name  is Tom.\r\n'.codeUnits);
    final imported = await readPassageFile(file);
    expect(imported.text, 'My name is Tom.');
    expect(imported.wordCount, 4);
    expect(File(file.path).existsSync(), isFalse);
  });

  test('đúng 1 MB thì nhận, hơn một byte thì báo quá lớn', () async {
    final line = 'word '.padRight(1024).codeUnits;
    final bytes = [for (var i = 0; i < 1024; i++) ...line];
    expect(bytes.length, maxTxtBytes);
    expect((await readPassageFile(write(bytes))).wordCount, 1024);

    final large = write([...bytes, 0x20]);
    await expectLater(
      readPassageFile(large),
      failsWith(ImportFailure.tooLarge),
    );
    expect(File(large.path).existsSync(), isFalse);
  });

  test('đúng 5.000 từ thì nhận, thêm một từ thì báo quá dài', () async {
    expect(
      (await readPassageFile(write(('word ' * 5000).codeUnits))).wordCount,
      5000,
    );
    await expectLater(
      readPassageFile(write(('word ' * 5001).codeUnits)),
      failsWith(ImportFailure.tooLong, words: 5001),
    );
  });

  test('.docx: nhận theo đuôi hoặc theo nội dung khi thiếu đuôi', () async {
    final bytes = docx(p('My name is Tom.'));
    for (final name in ['a.docx', 'A.DOCX ', 'khong-duoi']) {
      final file = write(bytes, name);
      expect((await readPassageFile(file)).text, 'My name is Tom.');
      expect(File(file.path).existsSync(), isFalse);
    }
    // Chữ thường đổi đuôi thành .docx không phải tệp Word.
    await expectLater(
      readPassageFile(write('Hello.'.codeUnits, 'a.docx')),
      failsWith(ImportFailure.unreadable),
    );
  });

  test(
    '.docx: hơn 1 MB vẫn nhận, hơn 20 MB, quá dài hoặc trống thì báo',
    () async {
      // Phần thêm sau zip như ảnh: không được đọc tới.
      List<int> padded(int length) {
        final bytes = docx(p('Hi.'));
        return [...List.filled(length - bytes.length, 0), ...bytes];
      }

      expect(
        (await readPassageFile(write(padded(maxTxtBytes + 1), 'a.docx'))).text,
        'Hi.',
      );
      await expectLater(
        readPassageFile(write(padded(maxDocxBytes + 1), 'a.docx')),
        throwsA(
          isA<ImportException>()
              .having((e) => e.failure, 'failure', ImportFailure.tooLarge)
              .having((e) => e.maxMegabytes, 'maxMegabytes', 20),
        ),
      );
      await expectLater(
        readPassageFile(write(docx(p('word ' * 5001)), 'a.docx')),
        failsWith(ImportFailure.tooLong, words: 5001),
      );
      await expectLater(
        readPassageFile(write(docx('<w:p/>'), 'a.docx')),
        failsWith(ImportFailure.empty),
      );
    },
  );

  test('tệp không có chữ, tệp nhị phân và tệp đã mất', () async {
    await expectLater(
      readPassageFile(write([])),
      failsWith(ImportFailure.empty),
    );
    await expectLater(
      readPassageFile(write(' \r\n\t'.codeUnits)),
      failsWith(ImportFailure.empty),
    );
    await expectLater(
      readPassageFile(write(List.filled(50, 0))),
      failsWith(ImportFailure.unreadable),
    );
    await expectLater(
      readPassageFile(const ImportFile(path: '/khong/co', name: 'a.txt')),
      failsWith(ImportFailure.unreadable),
    );
  });

  test('lỗi in ra không có tên hay nội dung tệp', () async {
    try {
      await readPassageFile(write(('mat ' * 5001).codeUnits, 'de-thi.txt'));
      fail('phải báo lỗi');
    } on ImportException catch (error) {
      expect('$error', isNot(contains('de-thi')));
      expect('$error', isNot(contains('mat')));
    }
  });

  test('tiêu đề bài mới lấy theo tên tệp', () {
    String title(String name) => ImportFile(path: '', name: name).title;
    expect(title('Unit 5.1 – Farm.txt'), 'Unit 5.1 – Farm');
    expect(title(' ghi chú '), 'ghi chú');
    expect(title(''), '');
  });
}
