import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/docx_import.dart';
import 'package:listening_studio/core/import/import_file.dart';

import '../../support/docx.dart';

Uint8List _fixture(String name) =>
    File('test/fixtures/import/$name.docx').readAsBytesSync();

String _numPr(int num, [int? level]) =>
    '<w:numPr>${level == null ? '' : '<w:ilvl w:val="$level"/>'}'
    '<w:numId w:val="$num"/></w:numPr>';

String _level(int level, String format, String text, {String extra = ''}) =>
    '<w:lvl w:ilvl="$level"><w:start w:val="1"/><w:numFmt w:val="$format"/>'
    '$extra<w:lvlText w:val="$text"/></w:lvl>';

String _num(int num, int abstract, [String overrides = '']) =>
    '<w:num w:numId="$num"><w:abstractNumId w:val="$abstract"/>$overrides'
    '</w:num>';

void main() {
  for (final (name, expected) in [
    (
      'word_plain',
      'Unit 7: At the farm\n\n'
          'Tom’s farm is very big — it has twenty cows.\n\n'
          'Name: Anna\nShe lives next door.\n\n'
          'Visit our website today.',
    ),
    (
      'word_table',
      'Look at the timetable.\n\n'
          'Day\nLesson\nMonday\nEnglish\nTuesday\nMaths and art\n\n'
          'Now answer the questions.',
    ),
    ('word_image', 'This is my school.\n\nIt is near the park.'),
    (
      'word_list',
      'Choose the best answer.\n\n'
          '1. Where is Tom?\n\na. At home\n\nb. At school\n\n'
          '2. Who is Anna?\n\na. His sister\n\nb. His friend\n\n'
          'Plain bullet\n\nGoodbye.',
    ),
    (
      'google_docs_handmade',
      'Listening practice\n\nListen and choose.\n\n'
          '1. What time is it?\n\na. Half past two\n\nb. Half past three\n\n'
          '2. Where are they?\n\na. At the zoo\n\n'
          'Teacher\nMs. Hoa\n\n'
          'Bring a pen\n\n“Good luck!” – see you soon.',
    ),
    // Có header, footer, footnote, bình luận, "nine" sửa thành "ten" khi bật
    // Track Changes, và một text box.
    (
      'word_mixed',
      'The train leaves at ten.\n\nPlease be on time.\n\n'
          'Text in a box.\n\nThe end.',
    ),
  ]) {
    test('đọc đúng tệp mẫu $name.docx', () {
      expect(parseDocx(_fixture(name)), expected);
    });
  }

  group('chữ trong đoạn', () {
    test('ký tự đặc biệt, trường và chữ bị xoá', () {
      expect(
        parseDocx(
          docx(
            '<w:p><w:pPr><w:tabs><w:tab w:val="left"/></w:tabs></w:pPr>'
            '<w:r><w:t>well</w:t><w:noBreakHyphen/><w:t>known</w:t>'
            '<w:tab/><w:t>&#8220;A &amp; B&#8221;</w:t>'
            '<w:softHyphen/><w:t> to\u00ADday</w:t><w:cr/><w:t>end</w:t></w:r>'
            '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
            '<w:r><w:instrText> PAGE </w:instrText></w:r>'
            '<w:r><w:t> 5</w:t></w:r>'
            '<w:moveFrom><w:r><w:t>moved</w:t></w:r></w:moveFrom>'
            '<w:del><w:r><w:t>gone</w:t></w:r></w:del>'
            '<w:sdt><w:sdtContent><w:r><w:t> kept</w:t></w:r></w:sdtContent>'
            '</w:sdt></w:p>',
          ),
        ),
        'well-known “A & B” today\nend 5 kept',
      );
    });

    test('dấu đoạn bị xoá khi bật Track Changes thì hai đoạn nhập làm một', () {
      expect(
        parseDocx(
          docx(
            p('Hello ', properties: '<w:rPr><w:del w:id="1"/></w:rPr>') +
                p('Tom.') +
                p('Bye.'),
          ),
        ),
        'Hello Tom.\n\nBye.',
      );
    });

    test('tiền tố XML khác w vẫn đọc được', () {
      expect(
        parseDocx(
          zip({
            'word/document.xml':
                '<x:document xmlns:x="urn:x" xmlns:a="urn:a"><x:body><x:p><x:r>'
                '<x:t>Hi</x:t><a:t>no</a:t></x:r></x:p></x:body></x:document>',
          }),
        ),
        'Hi',
      );
    });

    test('bảng lồng trong ô: vẫn mỗi ô một dòng, đúng thứ tự', () {
      String cell(String content) => '<w:tc>$content</w:tc>';
      String table(String cells) => '<w:tbl><w:tr>$cells</w:tr></w:tbl>';
      expect(
        parseDocx(
          docx(
            table(
                  cell(p('A') + table(cell(p('B')) + cell(p('C'))) + p('D')) +
                      cell(p('E')),
                ) +
                p('F') +
                table(cell(p('G'))),
          ),
        ),
        'A\nB\nC\nD\nE\n\nF\n\nG',
      );
    });
  });

  group('đánh số', () {
    test('nhiều cấp, La Mã, về lại 1 sau mục cha mới, số 0 thì bỏ', () {
      final numbering =
          '<w:abstractNum w:abstractNumId="0">'
          '${_level(0, 'upperRoman', '%1)')}'
          '${_level(1, 'decimal', '%1.%2')}'
          '${_level(2, 'upperLetter', '(%3)')}'
          '</w:abstractNum>${_num(1, 0)}';
      expect(
        parseDocx(
          docx(
            [
              for (final level in [0, 1, 1, 2, 0, 1, 2])
                p('x', properties: _numPr(1, level)),
              p('x', properties: _numPr(0)),
            ].join(),
            numbering: numbering,
          ),
        ),
        'I) x\n\nI.1 x\n\nI.2 x\n\n(A) x\n\nII) x\n\nII.1 x\n\n(A) x\n\nx',
      );
    });

    test('hai danh sách chung mẫu thì đếm tiếp, có startOverride thì lại', () {
      final numbering =
          '<w:abstractNum w:abstractNumId="0">${_level(0, 'decimal', '%1.')}'
          '</w:abstractNum>${_num(1, 0)}${_num(2, 0)}'
          '${_num(3, 0, '<w:lvlOverride w:ilvl="0"><w:startOverride w:val="5"/>'
          '</w:lvlOverride>')}';
      expect(
        parseDocx(
          docx(
            [
              for (final num in [1, 1, 2, 3, 3])
                p('x', properties: _numPr(num)),
            ].join(),
            numbering: numbering,
          ),
        ),
        '1. x\n\n2. x\n\n3. x\n\n5. x\n\n6. x',
      );
    });

    test('số nằm trong style, kể cả style kế thừa', () {
      final numbering =
          '<w:abstractNum w:abstractNumId="0">${_level(0, 'decimal', '%1.')}'
          '${_level(1, 'lowerLetter', '%2)', extra: '<w:pStyle w:val="Sub"/>')}'
          '</w:abstractNum>${_num(1, 0)}';
      final styles =
          '<w:style w:styleId="Q"><w:pPr>${_numPr(1)}</w:pPr></w:style>'
          '<w:style w:styleId="Q2"><w:basedOn w:val="Q"/></w:style>'
          '<w:style w:styleId="Sub"><w:pPr>${_numPr(1)}</w:pPr></w:style>'
          '<w:style w:styleId="Loop"><w:basedOn w:val="Loop"/></w:style>';
      String styled(String style) =>
          p('x', properties: '<w:pStyle w:val="$style"/>');
      expect(
        parseDocx(
          docx(
            ['Q', 'Q2', 'Sub', 'Loop', 'None'].map(styled).join(),
            numbering: numbering,
            styles: styles,
          ),
        ),
        '1. x\n\n2. x\n\na) x\n\nx\n\nx',
      );
    });

    test('List Style: mẫu chỉ trỏ tới style, các cấp nằm ở mẫu khác', () {
      String abstract(int id, String content) =>
          '<w:abstractNum w:abstractNumId="$id">$content</w:abstractNum>';
      String list(String numbering) => parseDocx(
        docx(
          [
            for (final num in [1, 2]) p('q', properties: _numPr(num)),
          ].join(),
          numbering: '$numbering${_num(1, 0)}${_num(2, 1)}',
        ),
      );
      const link = '<w:numStyleLink w:val="Quiz"/>';
      final levels = _level(0, 'decimal', '%1.');
      // Hai danh sách cùng một List Style thì đếm tiếp nhau.
      expect(
        list(
          abstract(0, link) + abstract(1, '<w:styleLink w:val="Quiz"/>$levels'),
        ),
        '1. q\n\n2. q',
      );
      // Style không có, trỏ vào chính nó, hoặc trỏ vòng: không số, không treo.
      const quiz = '<w:styleLink w:val="Quiz"/>';
      const other = '<w:styleLink w:val="Other"/>';
      const otherLink = '<w:numStyleLink w:val="Other"/>';
      expect(list(abstract(0, link) + abstract(1, levels)), 'q\n\n1. q');
      expect(list(abstract(0, quiz + link) + abstract(1, link)), 'q\n\nq');
      expect(
        list(abstract(0, quiz + otherLink) + abstract(1, other + link)),
        'q\n\nq',
      );
    });

    test('lvlRestart: mặc định đếm lại, 0 thì không, N thì theo cấp N', () {
      String list(String restart) => parseDocx(
        docx(
          [
            for (final level in [0, 1, 2, 1, 2, 0, 1, 2])
              p('x', properties: _numPr(1, level)),
          ].join(),
          numbering:
              '<w:abstractNum w:abstractNumId="0">${_level(0, 'decimal', '%1.')}'
              '${_level(1, 'lowerLetter', '%2.')}'
              '${_level(2, 'decimal', '(%3)', extra: restart)}'
              '</w:abstractNum>${_num(1, 0)}',
        ),
      ).replaceAll(' x', '').replaceAll('\n\n', ' ');
      expect(list(''), '1. a. (1) b. (1) 2. a. (1)');
      expect(list('<w:lvlRestart w:val="0"/>'), '1. a. (1) b. (2) 2. a. (3)');
      expect(list('<w:lvlRestart w:val="1"/>'), '1. a. (1) b. (2) 2. a. (1)');
    });

    test('quá Z thì lặp chữ như Word; số vô lý không làm phình bộ nhớ', () {
      String list(int start, String format) => parseDocx(
        docx(
          p('x', properties: _numPr(1)),
          numbering:
              '<w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0">'
              '<w:start w:val="$start"/><w:numFmt w:val="$format"/>'
              '<w:lvlText w:val="%1."/></w:lvl></w:abstractNum>${_num(1, 0)}',
        ),
      );
      expect(list(28, 'lowerLetter'), 'bb. x');
      expect(list(1994, 'lowerRoman'), 'mcmxciv. x');
      expect(list(2000000000, 'lowerLetter'), '2000000000. x');
      expect(list(2000000000, 'lowerRoman'), '2000000000. x');
      expect(list(-4, 'lowerLetter'), '-4. x');
    });
  });

  group('không đọc được', () {
    Matcher fails(ImportFailure failure) => throwsA(
      isA<ImportException>().having((e) => e.failure, 'failure', failure),
    );

    test('đặt mật khẩu: bằng Word và bằng mật khẩu zip', () {
      expect(
        () => parseDocx(_fixture('word_password')),
        fails(ImportFailure.passwordProtected),
      );
      expect(
        () => parseDocx(docx(p('Hi'), password: 'test')),
        fails(ImportFailure.passwordProtected),
      );
    });

    test('.doc và .xls cũ đổi đuôi: nhận theo mục trong tệp OLE', () {
      expect(
        () => parseDocx(_fixture('word97_renamed')),
        fails(ImportFailure.unsupportedDoc),
      );
      for (final (entry, failure) in [
        ('Workbook', ImportFailure.unsupportedXls),
        ('Book', ImportFailure.unsupportedXls),
        ('WordDocument', ImportFailure.unsupportedDoc),
        ('EncryptedPackage', ImportFailure.passwordProtected),
        ('PowerPoint Document', ImportFailure.unreadable),
        ('Bookmarks', ImportFailure.unreadable),
      ]) {
        expect(() => parseDocx(ole(entry)), fails(failure), reason: entry);
      }
    });

    test('zip khác, rỗng, XML hỏng', () {
      for (final (name, bytes) in [
        ('rỗng', Uint8List(0)),
        ('chữ thường', utf8.encode('Hello there.')),
        ('zip không phải Word', zip({'xl/workbook.xml': '<a/>'})),
        ('thẻ không đóng', zip({'word/document.xml': '<w:document><w:p>'})),
        ('document trống', zip({'word/document.xml': ''})),
        ('numbering hỏng', docx(p('Hi'), numbering: '<w:num>')),
      ]) {
        expect(
          () => parseDocx(bytes),
          fails(ImportFailure.unreadable),
          reason: name,
        );
      }
    });

    test('tệp bị cắt ở bất kỳ đâu hoặc hỏng vài byte thì không sập', () {
      final bytes = _fixture('word_list');
      for (var length = 0; length < bytes.length; length += 97) {
        expect(
          () => parseDocx(Uint8List.sublistView(bytes, 0, length)),
          fails(ImportFailure.unreadable),
        );
      }
      for (var i = 0; i < bytes.length; i += 97) {
        final damaged = Uint8List.fromList(bytes);
        damaged[i] ^= 0xFF;
        try {
          parseDocx(damaged);
        } on ImportException {
          // Hỏng ở phần không đọc tới thì vẫn ra chữ; ngoài ra chỉ được ném lỗi
          // này.
        }
      }
    });

    test('zip bomb bị chặn trước khi giải nén', () {
      final bomb = docx(p('a' * (maxDocxPartBytes + 1)));
      expect(bomb.length, lessThan(100 * 1024));
      expect(() => parseDocx(bomb), fails(ImportFailure.unreadable));

      // Khai kích thước nhỏ hơn thật: thư viện dừng ở mức đã khai.
      final data = ByteData.sublistView(bomb);
      var patched = 0;
      for (var i = 0; i + 46 < bomb.length; i++) {
        final signature = data.getUint32(i, Endian.little);
        if (signature == 0x02014b50) {
          data.setUint32(i + 24, 1000, Endian.little);
          patched++;
        } else if (signature == 0x04034b50) {
          data.setUint32(i + 22, 1000, Endian.little);
        }
      }
      expect(patched, 1);
      expect(() => parseDocx(bomb), fails(ImportFailure.unreadable));
    });

    test('gói có hai mục trùng tên thì từ chối', () {
      final bytes = zip({
        'word/document.xml': '<w:document/>',
        'word/documenT.xml': '<w:document/>',
      });
      final name = 'word/documenT.xml'.codeUnits;
      var renamed = 0;
      for (var i = 0; i + name.length <= bytes.length; i++) {
        if (String.fromCharCodes(bytes, i, i + name.length) ==
            'word/documenT.xml') {
          bytes[i + name.indexOf(0x54)] = 0x74;
          renamed++;
        }
      }
      expect(renamed, 2);
      expect(() => parseDocx(bytes), fails(ImportFailure.unreadable));
    });

    test('từ chối DTD nên không mở rộng entity', () {
      expect(
        () => parseDocx(
          zip({
            'word/document.xml':
                '<!DOCTYPE w:document [<!ENTITY x SYSTEM "file:///etc/hosts">]>'
                '<w:document><w:body><w:p><w:r><w:t>&x;</w:t></w:r></w:p>'
                '</w:body></w:document>',
          }),
        ),
        fails(ImportFailure.unreadable),
      );
    });
  });

  test('50 trang đọc xong dưới 2 giây', () {
    // 500 từ mỗi trang, mỗi run ba từ như Word hay chia khi có kiểm chính tả.
    const run =
        '<w:r w:rsidRPr="00CB10B9"><w:rPr><w:rFonts w:ascii="Arial"/>'
        '<w:sz w:val="24"/></w:rPr><w:t xml:space="preserve">one two three '
        '</w:t></w:r>';
    final bytes = docx('<w:p>${run * 25}</w:p>' * 340);
    final watch = Stopwatch()..start();
    final text = parseDocx(bytes);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect('\n\n'.allMatches(text).length, 339);
  });
}
