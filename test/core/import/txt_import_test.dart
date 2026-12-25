import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/txt_import.dart';

const _english =
    'A day at the farm\n\n'
    'My name is Tom. I live near York. “It’s lovely,” says Mum.\n'
    'We sell eggs at the café for £2.50 a box – fresh every day…\n\n'
    'After school, I feed Max.';
const _withVietnamese = '$_english\n\nTừ mới: nông trại, chuồng bò.';

Uint8List _utf16(String text, Endian endian) {
  final data = ByteData(text.length * 2);
  for (final (i, unit) in text.codeUnits.indexed) {
    data.setUint16(i * 2, unit, endian);
  }
  return data.buffer.asUint8List();
}

String? _parse(List<int> bytes) => parseTxt(Uint8List.fromList(bytes));

void main() {
  for (final (name, expected) in [
    ('utf8', _withVietnamese),
    ('utf8_bom', _withVietnamese),
    ('utf16le', _withVietnamese),
    ('utf16be', _withVietnamese),
    ('windows1252', _english),
  ]) {
    test('đọc đúng tệp mẫu $name.txt', () {
      final file = File('test/fixtures/import/$name.txt');
      expect(parseTxt(file.readAsBytesSync()), expected);
    });
  }

  test('UTF-16 không có BOM vẫn nhận ra', () {
    for (final endian in [Endian.little, Endian.big]) {
      expect(parseTxt(_utf16('Chào Tom.\nHi!', endian)), 'Chào Tom.\nHi!');
    }
  });

  test('CRLF, CR và ký tự ngắt dòng của Word đều thành một dòng mới', () {
    expect(
      _parse(utf8.encode('a\r\nb\rc\nd\u000Be\u2028f')),
      'a\nb\nc\nd\ne\nf',
    );
    expect(_parse(utf8.encode('One.\r\rTwo.')), 'One.\n\nTwo.');
  });

  test('bỏ khoảng trắng thừa nhưng giữ cách chia đoạn', () {
    expect(
      _parse(utf8.encode('\n\n  Hi\u00A0 \t there. \n \t \n\n\n Bye.\t\n\n')),
      'Hi there.\n\nBye.',
    );
    expect(_parse(utf8.encode('far\u200Bm \uFEFFhouse')), 'farm house');
  });

  test('đủ các ký tự riêng của Windows-1252', () {
    expect(_parse([0x80, 0x20, 0x8C, 0x20, 0x9F, 0x20, 0xFF]), '€ Œ Ÿ ÿ');
  });

  test('tệp rỗng hoặc chỉ có BOM ra chuỗi rỗng', () {
    expect(_parse([]), '');
    expect(_parse([0xEF, 0xBB, 0xBF]), '');
    expect(_parse([0xFF, 0xFE]), '');
  });

  test('tệp nhị phân đổi đuôi thành .txt thì không đọc', () {
    final zip = ZLibEncoder().convert(List.generate(5000, (i) => i * i % 251));
    expect(_parse([0x50, 0x4B, 3, 4, ...zip]), isNull);
    expect(_parse(List.filled(100, 0)), isNull);
  });

  test('vài ký tự điều khiển lạc vào thì chỉ bỏ chúng', () {
    expect(_parse([...utf8.encode('Hello there. ' * 20), 0x1A]), isNot(isNull));
    expect(_parse([...utf8.encode('Bye. ' * 40), 0x1A])!.endsWith('.'), isTrue);
  });
}
