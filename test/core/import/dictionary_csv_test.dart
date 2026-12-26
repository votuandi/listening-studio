import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/dictionary_csv.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:text_prep/text_prep.dart';

const _text = (
  word: 'Từ gốc',
  reading: 'Đọc thành',
  matchCase: 'Phân biệt hoa thường',
  yes: 'có',
);

ReadingRule _rule(String word, String reading, {bool matchCase = false}) =>
    (word: word, reading: reading, matchCase: matchCase);

void main() {
  test('export rồi import lại ra đúng từ điển, công thức Excel bị chặn', () {
    final rules = [
      _rule('Nguyễn', 'Win'),
      _rule('US', 'U S', matchCase: true),
      _rule('a, "b"', 'x; y'),
      _rule('=SUM(A1)', '+1 @x'),
      _rule('-ing', "'=x"),
      _rule("'tis", 'tiz'),
    ];
    final csv = buildDictionaryCsv(rules, _text);
    expect(csv, startsWith('\uFEFFTừ gốc,Đọc thành,Phân biệt hoa thường\r\n'));
    expect(csv, contains('\r\nUS,U S,có\r\n'));
    expect(csv, contains('"a, ""b""",x; y,'));
    for (final line in csv.split('\r\n').skip(1)) {
      expect(line, isNot(matches(r'^"?[=+@\-]')));
      expect(line, isNot(matches(r',"?[=+@\-]')));
    }
    final read = parseDictionaryCsv(csv);
    expect(read.rules, rules);
    expect(read.broken, isEmpty);
    expect(read.repeated, isEmpty);
  });

  test('báo đúng số dòng hỏng và dòng lặp như Excel hiện', () {
    final read = parseDictionaryCsv(
      'word;reading\n'
      'Hue;Hway\n'
      '\n'
      'Tet;\n'
      '"Ha\nLong";Ha Long Bay\n'
      'HUE;Hoo\n'
      '{x};y\n'
      '${'a' * 101};y\n'
      'US;U S;x\n'
      'us;them;TRUE\n',
    );
    expect(read.rules, [
      _rule('Hue', 'Hway'),
      _rule('Ha Long', 'Ha Long Bay'),
      _rule('US', 'U S', matchCase: true),
      _rule('us', 'them', matchCase: true),
    ]);
    expect(read.broken, [4, 7, 8]);
    expect(read.repeated, [6]);
  });

  test('không có dòng tiêu đề thì dòng đầu cũng là một mục', () {
    expect(parseDictionaryCsv('Hue,Hway').rules, [_rule('Hue', 'Hway')]);
    expect(
      () => parseDictionaryCsv('Từ gốc,Đọc thành\n'),
      throwsA(
        isA<ImportException>().having(
          (e) => e.failure,
          'failure',
          ImportFailure.empty,
        ),
      ),
    );
  });

  test('đọc tệp UTF-8, UTF-16 của Excel rồi xoá bản tạm; tệp Excel thì từ '
      'chối', () async {
    final directory = Directory.systemTemp.createTempSync('ls_csv_');
    addTearDown(() => directory.deleteSync(recursive: true));
    Future<List<ReadingRule>> read(List<int> bytes) async {
      final file = File('${directory.path}/a')..writeAsBytesSync(bytes);
      try {
        return (await readDictionaryFile(
          ImportFile(path: file.path, name: 'a.csv'),
        )).rules;
      } finally {
        expect(file.existsSync(), isFalse);
      }
    }

    final expected = [_rule('Huế', 'Hway')];
    expect(await read(utf8.encode('\uFEFFHuế,Hway\r\n')), expected);
    final utf16 = Uint16List.fromList('\uFEFFHuế\tHway\r\n'.codeUnits);
    expect(await read(utf16.buffer.asUint8List()), expected);
    await expectLater(
      read([0x50, 0x4B, 3, 4, 0, 0, 0, 0]),
      throwsA(isA<ImportException>()),
    );
  });

  test('nháy sai cấu trúc thì báo đúng dòng đó, không gộp dòng sau', () {
    var read = parseDictionaryCsv('word,reading\nHue,"Hway\nNam,Nam\n');
    expect(read.rules, [_rule('Nam', 'Nam')]);
    expect(read.broken, [2]);

    read = parseDictionaryCsv(
      'word,reading\r\n'
      'Hue,"Hway"x\r\n'
      '"Ha\r\nLong" ,"Ha ""Long"" Bay"\r\n'
      'Tet,"Tet\r\n'
      'Lan,"Lahn"\r\n'
      'a"b,5" pipe\r\n'
      'Nam,"Nam',
    );
    expect(read.rules, [
      _rule('Ha Long', 'Ha "Long" Bay'),
      _rule('Lan', 'Lahn'),
    ]);
    expect(read.broken, [2, 4, 6, 7]);
  });

  test('từ điển đầy: export rồi import lại ra y như cũ', () async {
    final random = Random(7);
    const chars = 'ế"\',;=+-ngưỡ 李\u{1F600}';
    final runes = chars.runes.toList();
    String text(int i) {
      final out = StringBuffer('$i"');
      while (out.length < 97) {
        out.writeCharCode(runes[random.nextInt(runes.length)]);
      }
      return tidyDictionaryText('=$out');
    }

    final rules = [
      for (var i = 0; i < 5000; i++)
        _rule(text(i), i.isEven ? text(i) : 'ế' * 100, matchCase: i % 3 == 0),
    ];
    final directory = Directory.systemTemp.createTempSync('ls_csv_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/a')
      ..writeAsStringSync(buildDictionaryCsv(rules, _text));
    final read = await readDictionaryFile(
      ImportFile(path: file.path, name: 'a.csv'),
    );
    expect(read.rules, rules);
    expect(read.broken, isEmpty);
    expect(read.repeated, isEmpty);
  });

  group('dấu nháy kép chỉ ở đầu và cuối ô, hoặc viết đôi trong ô có nháy', () {
    // Cách viết một ô và chữ trong ô, null là sai. D là dấu phân cách.
    const cells = {
      'Hway': 'Hway',
      '  Hway  ': 'Hway',
      '"Hway"': 'Hway',
      ' "Hway"': 'Hway',
      '"Hway"  ': 'Hway',
      ' \u00A0"HwayD City" ': 'HwayD City',
      '"a ""b"" c"': 'a "b" c',
      ' "HwayD ""x""" ': 'HwayD "x"',
      '“Hway”': '“Hway”',
      ' “Hway” x': '“Hway” x',
      '"“HwayD City”"': '“HwayD City”',
      '"Hway': null,
      ' "Hway': null,
      ' "Hway"x': null,
      '"Hway" x': null,
      '"Hway""': null,
      'Hway"': null,
      'Hw"ay': null,
      'Hw""ay': null,
      ' x "Hway"': null,
      '5" pipe': null,
    };
    for (final delimiter in [',', ';', '\t']) {
      for (final MapEntry(key: source, value: content) in cells.entries) {
        final raw = source.replaceAll('D', delimiter);
        // Khoảng trắng liền nhau, kể cả tab, được gọn lại khi lưu.
        final text = content == null
            ? null
            : tidyDictionaryText(content.replaceAll('D', delimiter));
        test('${jsonEncode(delimiter)} ${jsonEncode(raw)}', () {
          for (final isWord in [true, false]) {
            final row = isWord ? '$raw${delimiter}ok' : 'ok$delimiter$raw';
            final read = parseDictionaryCsv(
              'word${delimiter}reading\r\n$row\r\nNam${delimiter}Nam\r\n',
            );
            expect(read.rules, [
              if (text != null) isWord ? _rule(text, 'ok') : _rule('ok', text),
              _rule('Nam', 'Nam'),
            ]);
            expect(read.broken, [if (text == null) 2]);
          }
        });
      }
    }
  });

  test('dòng nhập được thì không mất ký tự nào', () {
    final random = Random(30);
    String some(List<String> pieces, int most) => [
      for (var n = 1 + random.nextInt(most); n > 0; n--)
        pieces[random.nextInt(pieces.length)],
    ].join();
    String cell() {
      final spaces = ['', '', ' ', '  '];
      final content = random.nextBool()
          ? 'a${some(['a', 'b', ' ', '“', ';', "'"], 5)}'
          : '"a${some(['a', 'b', ' ', '""', ',', ';', '”'], 6)}"';
      return '${some(spaces, 1)}$content${some(spaces, 1)}';
    }

    var read = 0;
    var broken = 0;
    for (var i = 0; i < 20000; i++) {
      var line = [
        cell(),
        cell(),
        if (random.nextInt(4) == 0) some(['x', '"x"', '', ' x '], 1),
      ].join(',');
      // Một nửa số dòng bị gõ nhầm: thừa hoặc thiếu một ký tự.
      if (random.nextBool()) {
        final at = random.nextInt(line.length);
        line = line.replaceRange(
          at,
          at + random.nextInt(2),
          some(['"', '"', ',', 'a', ' ', ''], 1),
        );
      }
      final result = parseDictionaryCsv('word,reading\n$line\nNam,Nam\n');
      expect(result.rules.last, _rule('Nam', 'Nam'), reason: line);
      if (result.rules.length == 1) {
        broken++;
        continue;
      }
      read++;
      final rule = result.rules.first;
      String bare(String text) => text
          .replaceAll(RegExp(r'[\s"]'), '')
          .replaceFirst(RegExp(r',+$'), '');
      String quotes(String text) => text.replaceAll(RegExp('[^"]'), '');
      final cells = [rule.word, rule.reading, if (rule.matchCase) 'x'];
      // Cột cuối trống thì chỉ còn dấu phân cách.
      expect(bare(line), bare(cells.join(',')), reason: line);
      final inside = quotes(cells.join()).length * 2;
      final outside = quotes(line).length - inside;
      expect(outside, isIn([0, 2, 4, 6]), reason: line);
    }
    // Đủ cả hai loại dòng thì phép thử mới có nghĩa.
    expect(read, greaterThan(8000));
    expect(broken, greaterThan(3000));
  });

  test('chữ thừa ra ngoài các cột thì báo dòng hỏng thay vì bỏ mất', () {
    var read = parseDictionaryCsv('Hue,Hway, City\nUS,U S,x\nus,us,Không\n');
    expect(read.broken, [1]);
    expect(read.rules, [_rule('US', 'U S', matchCase: true)]);
    // Cột có tên riêng trong tiêu đề thì bỏ qua được.
    read = parseDictionaryCsv(
      'word,reading,case,note\nHue,Hway,,old city\nTet,Tet,,a,b\n',
    );
    expect(read.rules, [_rule('Hue', 'Hway')]);
    expect(read.broken, [3]);
  });
}
