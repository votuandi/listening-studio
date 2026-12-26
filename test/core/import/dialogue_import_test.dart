import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/dialogue_import.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/core/import/sheet_builder.dart';
import 'package:listening_studio/core/import/xlsx_import.dart';
import 'package:listening_studio/domain/dialogue_import.dart';

import '../../support/docx.dart';
import '../../support/import_files.dart';
import '../../support/xlsx.dart';

typedef _Row = (int, String, String);

List<_Row> _rows(ImportSheet sheet) => [
  for (final row in sheet.rows) (row.number, row.speaker, row.line),
];

Matcher _failsWith(ImportFailure failure) => throwsA(
  isA<ImportException>().having((e) => e.failure, 'failure', failure),
);

Uint8List _utf16le(String text) => Uint8List.fromList([
  0xFF, 0xFE, //
  for (final unit in text.codeUnits) ...[unit & 0xFF, unit >> 8],
]);

void main() {
  Future<ImportSheet> csv(String text) async =>
      (await readDialogueFile(writeImportFile(text, name: 'a.csv'))).single;
  Future<List<ImportSheet>> excel(Uint8List bytes, [String name = 'a.xlsx']) =>
      readDialogueFile(writeImportBytes(bytes, name: name));

  test('tag trong .csv và .xlsx giữ nguyên từng ký tự', () async {
    const line = '{spell:SMITH} [pause 3] {say:read|red}, {digits:0912 345}';
    expect(_rows(await csv('Tom,"$line"\n')), [(1, 'Tom', line)]);
    final book = await excel(
      xlsx({
        'A': xlsxRows([('Tom', line)]),
      }),
    );
    expect(_rows(book.single), [(1, 'Tom', line)]);
  });

  group('.csv', () {
    const pairs = [(1, 'Speaker', 'Line'), (2, 'Tom', 'Hi, Ann.')];

    for (final (name, text) in [
      ('dấu phẩy', 'Speaker,Line\r\nTom,"Hi, Ann."\r\n'),
      ('dấu chấm phẩy', 'Speaker;Line\r\nTom;Hi, Ann.\r\n'),
      ('tab', 'Speaker\tLine\nTom\tHi, Ann.'),
      ('dòng sep= của Excel', 'sep=;\r\nSpeaker;Line\r\nTom;Hi, Ann.'),
      ('cột thừa', 'Speaker,Line,Note\nTom,"Hi, Ann.",slow\n'),
    ]) {
      test(name, () async => expect(_rows(await csv(text)), pairs));
      test('$name, có BOM', () async {
        expect(_rows(await csv('\uFEFF$text')), pairs);
      });
    }

    test('dấu phẩy trong mọi lời thoại không làm nhầm dấu phân cách', () async {
      final sheet = await csv(
        'Tom;Well, yes, I do, thanks.\nAnn;Oh, good, then, bye.\n'
        'Tom;Yes, bye, Ann, dear.\nAnn;One, two, three, go.',
      );
      expect(sheet.rows.first.speaker, 'Tom');
      expect(sheet.rows.first.line, 'Well, yes, I do, thanks.');
      final comma = await csv('Tom,One; two\nAnn,Three; four\nTom,Five; six');
      expect(_rows(comma).first, (1, 'Tom', 'One; two'));
    });

    for (final (name, text, expected) in <(String, String, List<_Row>)>[
      (
        'chấm phẩy, mọi lời có dấu phẩy',
        'Tom;Hi, Mai.\nMai;Hello, Tom.',
        [(1, 'Tom', 'Hi, Mai.'), (2, 'Mai', 'Hello, Tom.')],
      ),
      (
        'chấm phẩy, một dòng',
        'Tom;Hello, how are you?',
        [(1, 'Tom', 'Hello, how are you?')],
      ),
      (
        'chấm phẩy, có tiêu đề',
        'Speaker;Line\nTom;Hi, Mai.',
        [(1, 'Speaker', 'Line'), (2, 'Tom', 'Hi, Mai.')],
      ),
      (
        'chấm phẩy, tên trống và cột thừa',
        'Tom;Hi, Mai.;a, b\n;Bye, Mai.;c, d',
        [(1, 'Tom', 'Hi, Mai.'), (2, '', 'Bye, Mai.')],
      ),
      (
        'chấm phẩy, ô nhiều dòng đều có dấu phẩy',
        'Tom;"One, a\nTwo, b\nThree, c\nFour, d"',
        [(1, 'Tom', 'One, a\nTwo, b\nThree, c\nFour, d')],
      ),
      (
        'chấm phẩy, một tên có dấu phẩy',
        'Lee, Tom;Hi.\nMai;Hello.',
        [(1, 'Lee, Tom', 'Hi.'), (2, 'Mai', 'Hello.')],
      ),
      (
        'phẩy, mọi lời có dấu chấm phẩy',
        'Tom,Hi; Mai.\nMai,Hello; Tom.',
        [(1, 'Tom', 'Hi; Mai.'), (2, 'Mai', 'Hello; Tom.')],
      ),
      (
        'phẩy, một dòng',
        'Tom,Hello; how are you?',
        [(1, 'Tom', 'Hello; how are you?')],
      ),
      (
        'phẩy, có tiêu đề',
        'Speaker,Line\nTom,Hi; Mai.',
        [(1, 'Speaker', 'Line'), (2, 'Tom', 'Hi; Mai.')],
      ),
      (
        'tab, lời có cả phẩy và chấm phẩy',
        'Tom\tHi, Mai; bye.\nMai\tOh, Tom; bye.',
        [(1, 'Tom', 'Hi, Mai; bye.'), (2, 'Mai', 'Oh, Tom; bye.')],
      ),
      ('tab, một dòng', 'Tom\tHi, Mai; bye.', [(1, 'Tom', 'Hi, Mai; bye.')]),
    ]) {
      test('chọn dấu phân cách: $name', () async {
        expect(_rows(await csv(text)), expected);
      });
    }

    test('nháy kép, xuống dòng và dấu phân cách trong ô', () async {
      final sheet = await csv(
        'Tom,"He said ""hi"", then left.\r\nReally; yes."\r\nAnn,Say "hi".\r\n',
      );
      expect(_rows(sheet), [
        (1, 'Tom', 'He said "hi", then left.\nReally; yes.'),
        (2, 'Ann', 'Say "hi".'),
      ]);
    });

    test('dòng trống ở giữa còn đúng số dòng, ở đầu và cuối thì bỏ', () async {
      final sheet = await csv('\n,\nTom,Hi.\n\n,\nAnn,Bye.\n\n,\n');
      expect(_rows(sheet), [
        (3, 'Tom', 'Hi.'),
        (4, '', ''),
        (5, '', ''),
        (6, 'Ann', 'Bye.'),
      ]);
    });

    test('tệp Excel lưu: UTF-8 có BOM, và UTF-16 phân cách bằng tab', () async {
      for (final name in ['excel_utf8.csv', 'excel_unicode_tab.csv']) {
        final sheets = await readDialogueFile(copyImportFixture(name));
        expect(_rows(sheets.single), [
          (1, 'Speaker', 'Line'),
          (2, 'Lan', 'He said "hi", then left; ok? Chào.'),
          (3, 'Tom', 'One.\nTwo.'),
        ], reason: name);
        expect(sheets.single.hasHeader, isTrue);
      }
    });

    test('UTF-16 dấu phẩy, Windows-1252', () async {
      for (final bytes in [
        _utf16le('Tom,Café – £5'),
        Uint8List.fromList([
          ...'Tom,Caf'.codeUnits,
          0xE9,
          0x20,
          0x96,
          0x20,
          0xA3,
          0x35,
        ]),
      ]) {
        expect(_rows((await excel(bytes, 'a.csv')).single), [
          (1, 'Tom', 'Café – £5'),
        ]);
      }
    });

    test('chỉ có một cột thì không có lời thoại nào', () async {
      expect(_rows(await csv('Tom\nAnn')), [(1, 'Tom', ''), (2, 'Ann', '')]);
    });
  });

  group('dòng tiêu đề', () {
    test('tiêu đề đảo cột thì đọc cột theo tiêu đề', () async {
      const expected = [
        (1, 'Speaker', 'Line'),
        (2, 'Tom', 'Hi, Mai.'),
        (3, 'Mai', 'Bye, Tom.'),
      ];
      final fromCsv = await csv('Line;Speaker\nHi, Mai.;Tom\nBye, Tom.;Mai');
      final fromExcel = (await excel(
        xlsx({
          'A': xlsxRows([
            ('Line', 'Speaker'),
            ('Hi, Mai.', 'Tom'),
            ('Bye, Tom.', 'Mai'),
          ]),
        }),
      )).single;
      for (final sheet in [fromCsv, fromExcel]) {
        expect(sheet.hasHeader, isTrue);
        expect(_rows(sheet), expected);
      }
    });

    for (final (a, b, expected) in [
      ('Speaker', 'Line', true),
      ('SPEAKER', 'line', true),
      (' Nhân  Vật ', 'LỜI THOẠI:', true),
      ('Nha\u0302n va\u0323\u0302t', 'Lời thoại', true),
      ('nhan vat', 'loi thoai', true),
      ('Lời thoại', 'Nhân vật', true),
      ('Name', 'Hello there.', false),
      ('Tom', 'Line', false),
      ('Tom', 'Hello.', false),
      ('', 'Line', false),
    ]) {
      test('"$a" | "$b": $expected', () async {
        expect((await csv('$a,$b\nTom,Hi.')).hasHeader, expected);
      });
    }
  });

  group('.xlsx', () {
    test('tệp Excel lưu: 25 dòng, dòng 17 trống, hai sheet', () async {
      final sheets = await readDialogueFile(
        copyImportFixture('excel_hotel.xlsx'),
      );
      expect([for (final s in sheets) s.name], ['Sheet1', 'Sheet2']);
      final rows = _rows(sheets.first);
      expect(rows, hasLength(26));
      expect(rows[0], (1, 'Speaker', 'Line'));
      expect(rows[2].$3, "Hi, I'd like to book a room for two nights, please.");
      expect(rows[16], (17, 'Manager', ''));
      expect(sheets.first.hasHeader, isTrue);
      expect(_rows(sheets.last), [(1, 'Tom', 'Hello from sheet two.')]);
      expect(sheets.last.hasHeader, isFalse);
    });

    test(
      'tệp Excel lưu: công thức, số, giờ, ngày, ô gộp, dòng trống',
      () async {
        final sheets = await readDialogueFile(
          copyImportFixture('excel_cells.xlsx'),
        );
        // Sheet ẩn và sheet trống không được đưa ra để chọn.
        expect(sheets.single.name, 'Unit 5');
        expect(sheets.single.hasHeader, isTrue);
        expect(_rows(sheets.single), [
          (1, 'Nhân vật', 'Lời thoại'),
          (2, '', ''),
          (3, 'Tom', 'Hello.'),
          (4, '', ''),
          (5, 'tom', 'Second.'),
          (6, '', 'Same speaker.'),
          (7, 'Anna', 'It is 5 pounds.'),
          (8, 'Tom', '42'),
          (9, '', '0.3'),
          (10, '', '7:30'),
          (11, '', '15/12/2026'),
          (12, '', '25%'),
          (13, 'Anna', 'First line.\nSecond line.'),
          (14, 'Tom', 'Merged one.'),
          (15, '', 'Merged two.'),
          (16, 'Anna', 'Bold word here.'),
          (17, 'Tom', ''),
          (18, 'Anna', 'TRUE'),
        ]);
      },
    );

    test('dòng và ô không ghi địa chỉ, đường dẫn tuyệt đối', () async {
      final sheets = await excel(
        xlsx(
          {
            'A &amp; B':
                '<row><c t="str"><v>Tom</v></c><c t="str"><v>Hi.</v></c></row>'
                '<row/><row><c/><c t="s"><v>1</v></c></row>',
          },
          strings: '<si/><si><t>One_x000D_\nTwo</t><rPh><t>x</t></rPh></si>',
          target: '/xl/worksheets/',
        ),
      );
      expect(sheets.single.name, 'A & B');
      expect(_rows(sheets.single), [
        (1, 'Tom', 'Hi.'),
        (2, '', ''),
        (3, '', 'One\nTwo'),
      ]);
    });

    test('dạng số tự đặt', () async {
      const codes = {
        'h:mm AM/PM': '7:30',
        '[h]:mm': '7:30',
        '[\$-409]d mmm yyyy h:mm': '30/12/1899 7:30',
        'mmm-yy': '30/12/1899',
        '0.0%': '31.25%',
        '#,##0.00 "đồng"': '0.3125',
        r'0.00\d': '0.3125',
        '[Red]0.00': '0.3125',
      };
      final sheets = await excel(
        xlsx(
          {
            'A': [
              for (final i in Iterable<int>.generate(codes.length))
                '<row><c/><c s="$i"><v>0.3125</v></c></row>',
            ].join(),
          },
          styles:
              '<numFmts>${[for (final (i, code) in codes.keys.indexed) '<numFmt numFmtId="${200 + i}" formatCode="${code.replaceAll('"', '&quot;')}"/>'].join()}</numFmts>'
              '<cellStyleXfs><xf numFmtId="14"/></cellStyleXfs><cellXfs>'
              '${[for (final i in Iterable<int>.generate(codes.length)) '<xf numFmtId="${200 + i}"/>'].join()}'
              '</cellXfs>',
        ),
      );
      expect([for (final row in sheets.single.rows) row.line], codes.values);
    });

    test('tệp .xlsx thật mang đuôi .xls thì đọc được', () async {
      final file = copyImportFixture('excel_hotel.xlsx');
      final sheets = await readDialogueFile(
        ImportFile(path: file.path, name: 'hotel.xls'),
      );
      expect(sheets, hasLength(2));
    });
  });

  group('từ chối', () {
    final pair = xlsxRows([('Tom', 'Hi.')]);
    final xlsBytes = File('test/fixtures/import/excel97.xls').readAsBytesSync();

    for (final (name, bytes, file, failure) in [
      ('.xls của Excel', xlsBytes, 'a.xls', ImportFailure.unsupportedXls),
      ('.xls đổi đuôi', xlsBytes, 'a.xlsx', ImportFailure.unsupportedXls),
      ('.xls đổi đuôi .csv', xlsBytes, 'a.csv', ImportFailure.unsupportedXls),
      (
        'HTML đuôi .xls',
        utf8.encode('<table>'),
        'a.xls',
        ImportFailure.unsupportedXls,
      ),
      ('.xlsx hỏng', utf8.encode('PK'), 'a.xlsx', ImportFailure.unreadable),
      ('.docx đổi đuôi', docx(p('Hi')), 'a.xlsx', ImportFailure.unreadable),
      (
        'PDF đuôi .csv',
        utf8.encode('%PDF-1.7 a,b'),
        'a.csv',
        ImportFailure.unreadable,
      ),
      (
        'nhị phân đuôi .csv',
        Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9]),
        'a.csv',
        ImportFailure.unreadable,
      ),
      ('tệp 0 byte', Uint8List(0), 'a.csv', ImportFailure.empty),
      (
        '.csv không có chữ',
        utf8.encode(',\n , \n'),
        'a.csv',
        ImportFailure.empty,
      ),
      (
        '.xlsx không có chữ',
        xlsx({'A': '<row/>'}),
        'a.xlsx',
        ImportFailure.empty,
      ),
      (
        'chỉ có sheet ẩn',
        xlsx({'A': pair}, hidden: {'A'}),
        'a.xlsx',
        ImportFailure.empty,
      ),
      (
        'zip có mật khẩu',
        xlsx({'A': pair}, password: 'x'),
        'a.xlsx',
        ImportFailure.passwordProtected,
      ),
      (
        '.csv quá 1 MB',
        Uint8List(maxTextFileBytes + 1)
          ..fillRange(0, maxTextFileBytes + 1, 0x61),
        'a.csv',
        ImportFailure.tooLarge,
      ),
      (
        'chữ ở dòng quá xa',
        xlsx({'A': '$pair${xlsxRow(maxSheetRows + 1, 'Tom', 'x')}'}),
        'a.xlsx',
        ImportFailure.tooManyRows,
      ),
      (
        'có DTD',
        xlsx(
          {'A': pair},
          extra: {
            'xl/sharedStrings.xml': '<!DOCTYPE a [<!ENTITY b "c">]><sst/>',
          },
          strings: '',
        ),
        'a.xlsx',
        ImportFailure.unreadable,
      ),
    ]) {
      test(name, () async {
        final source = writeImportBytes(bytes, name: file);
        await expectLater(readDialogueFile(source), _failsWith(failure));
        expect(File(source.path).existsSync(), isFalse);
      });
    }

    test(
      'mật khẩu mở tệp của Excel',
      () => expectLater(
        readDialogueFile(copyImportFixture('excel_password.xlsx')),
        _failsWith(ImportFailure.passwordProtected),
      ),
    );

    test('một phần, hoặc nhiều phần cộng lại, bung ra quá lớn', () async {
      String filler(int size) => '$pair<!--${' ' * size}-->';
      await expectLater(
        excel(xlsx({'A': filler(maxXlsxPartBytes)})),
        _failsWith(ImportFailure.unreadable),
      );
      final half = filler(maxXlsxPartBytes ~/ 2);
      expect(await excel(xlsx({'A': half})), hasLength(1));
      await expectLater(
        excel(xlsx({'A': half, 'B': half})),
        _failsWith(ImportFailure.unreadable),
      );
    });

    test(
      'một chuỗi dài dùng lại ở nhiều ô',
      () => expectLater(
        excel(
          xlsx({
            'A': '<row><c/><c t="s"><v>0</v></c></row>' * 2000,
          }, strings: '<si><t>${'word ' * 6000}</t></si>'),
        ),
        _failsWith(ImportFailure.tooLarge),
      ),
    );
  });

  test('nhận ra tệp hội thoại, kể cả khi không có đuôi', () async {
    for (final (bytes, name, expected) in [
      (utf8.encode('Tom,Hi'), 'a.CSV', true),
      (xlsx({'A': ''}), 'a.xlsx', true),
      (xlsx({'A': ''}), 'bai 5', true),
      (docx(p('Hi')), 'bai 5', false),
      (docx(p('Hi')), 'a.docx', false),
      (utf8.encode('Tom,Hi'), 'a.txt', false),
      (utf8.encode('PK\x03\x04 hỏng'), 'bai 5', false),
    ]) {
      final file = writeImportBytes(bytes, name: name);
      expect(await isDialogueFile(file), expected, reason: name);
      expect(File(file.path).existsSync(), isTrue);
    }
    expect(
      await isDialogueFile(const ImportFile(path: '/khong/co', name: 'x')),
      isFalse,
    );
  });
}
