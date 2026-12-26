import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/core/import/passage_import.dart';

import '../../support/docx.dart';

class _FakePicker extends FilePickerPlatform {
  List<String>? extensions;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    extensions = allowedExtensions;
    throw PlatformException(code: 'unknown', message: '/tmp/de-thi.doc');
  }
}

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

  test(
    'trình chọn cho chọn cả .doc, .xls; lỗi hệ thống không lộ tên',
    () async {
      final picker = FilePickerPlatform.instance = _FakePicker();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await expectLater(
        container.read(pickPassageFileProvider)(),
        throwsA(
          isA<ImportException>().having(
            (e) => '$e',
            'toString',
            'ImportException(unreadable, PlatformException)',
          ),
        ),
      );
      expect(picker.extensions, ['txt', 'docx', 'doc', 'xls']);
    },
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
    expect(bytes.length, maxTextFileBytes);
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

  test('tag giữ nguyên từng ký tự, số từ không tính cú pháp', () async {
    const typed = 'I am {spell:SMITH}. [pause 3]\n\n{say:read|red} [pause';
    final imported = await readPassageFile(write(utf8.encode(typed)));
    expect(imported.text, typed);
    expect(imported.wordCount, 5);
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
        (await readPassageFile(write(padded(maxTextFileBytes + 1), 'a.docx')))
            .text,
        'Hi.',
      );
      await expectLater(
        readPassageFile(write(padded(maxOfficeFileBytes + 1), 'a.docx')),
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

  test('.doc, .xls cũ: báo chưa hỗ trợ, dù quá lớn hay tên viết hoa', () async {
    final big = [...ole('WordDocument'), ...List.filled(maxOfficeFileBytes, 0)];
    for (final (name, bytes, failure) in [
      ('de-thi.doc', ole('WordDocument'), ImportFailure.unsupportedDoc),
      ('DE THI.DOC ', big, ImportFailure.unsupportedDoc),
      ('rtf.doc', r'{\rtf1 Hello}'.codeUnits, ImportFailure.unsupportedDoc),
      ('web.doc', '<html>Hi</html>'.codeUnits, ImportFailure.unsupportedDoc),
      ('doi-duoi.docx', ole('WordDocument'), ImportFailure.unsupportedDoc),
      ('khong-duoi', ole('WordDocument'), ImportFailure.unsupportedDoc),
      ('diem.xls', ole('Workbook'), ImportFailure.unsupportedXls),
      ('DIEM.XLS', 'a\tb'.codeUnits, ImportFailure.unsupportedXls),
      ('khong-duoi', ole('Workbook'), ImportFailure.unsupportedXls),
    ]) {
      final file = write(bytes, name);
      await expectLater(readPassageFile(file), failsWith(failure));
      expect(File(file.path).existsSync(), isFalse, reason: name);
    }
  });

  test('tệp Word mới mang đuôi .doc vẫn đọc được', () async {
    final file = write(docx(p('My name is Tom.')), 'a.doc');
    expect((await readPassageFile(file)).text, 'My name is Tom.');
  });

  test('tệp 0 byte báo không có chữ, dù đuôi gì', () async {
    for (final name in ['a.txt', 'a.docx', 'a.doc', 'a.xls', 'khong-duoi']) {
      await expectLater(
        readPassageFile(write([], name)),
        failsWith(ImportFailure.empty),
        reason: name,
      );
    }
  });

  test('PDF, RTF và ảnh báo không đọc được, không thành chữ rác', () async {
    // Toàn ký tự in được, nên kiểm tra tỉ lệ ký tự điều khiển không bắt được.
    final padding = List.filled(maxTextFileBytes, 0x41);
    for (final (name, head) in [
      ('a.pdf', '%PDF-1.4\n1 0 obj'),
      ('doi-duoi.txt', '%PDF-1.4\n1 0 obj'),
      ('a.rtf', r'{\rtf1 Hello}'),
      ('khong-duoi', '\x89PNG\r\n\x1A\n'),
      ('a.jpg', '\xFF\xD8\xFF\xE0'),
    ]) {
      for (final tail in [<int>[], padding]) {
        await expectLater(
          readPassageFile(write([...head.codeUnits, ...tail], name)),
          failsWith(ImportFailure.unreadable),
          reason: name,
        );
      }
    }
  });

  test('lỗi in ra có loại lỗi gốc, không có đường dẫn', () async {
    try {
      await readPassageFile(
        const ImportFile(path: '/khong/de-thi.txt', name: 'de-thi.txt'),
      );
      fail('phải báo lỗi');
    } on ImportException catch (error) {
      expect('$error', 'ImportException(unreadable, PathNotFoundException)');
    }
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
