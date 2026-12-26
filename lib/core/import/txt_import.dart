import 'dart:convert';
import 'dart:typed_data';

/// Chữ trong một tệp .txt, đã chuẩn hoá; `null` khi [bytes] không phải văn bản.
String? parseTxt(Uint8List bytes) {
  final text = decodeText(bytes);
  return text == null ? null : normalizeImportedText(text);
}

/// Giải mã theo bảng mã đoán được, chưa chuẩn hoá; `null` khi [bytes] không
/// phải văn bản.
String? decodeText(Uint8List bytes) {
  final text = _decode(bytes);
  final controls = _controls.allMatches(text).length;
  // Tệp nhị phân đổi đuôi có hơn 10% ký tự điều khiển.
  return controls * 100 > text.length ? null : text;
}

/// Mọi kiểu xuống dòng thành `\n`, bỏ khoảng trắng thừa trong dòng và dòng
/// trống thừa. Dòng trống giữa hai đoạn được giữ. Ký tự điều khiển, dấu gạch nối
/// mềm và ký tự không độ rộng bị bỏ.
String normalizeImportedText(String text) => text
    .replaceAll(_controls, '')
    .replaceAll(_invisible, '')
    .replaceAll(_lineBreaks, '\n')
    .replaceAll(_spaces, ' ')
    .split('\n')
    .map((line) => line.trim())
    .join('\n')
    .replaceAll(_extraBlankLines, '\n\n')
    .trim();

final _controls = RegExp(r'[\x00-\x08\x0E-\x1F\x7F-\x9F]');
final _invisible = RegExp('[\u00AD\u200B\uFEFF]');
final _lineBreaks = RegExp('\r\n|[\r\u000B\f\u2028\u2029]');
final _spaces = RegExp(r'[^\S\n]+');
final _extraBlankLines = RegExp(r'\n{3,}');

String _decode(Uint8List bytes) {
  if (_utf16Endian(bytes) case final endian?) {
    final data = ByteData.sublistView(bytes);
    return String.fromCharCodes([
      for (var i = 0; i + 1 < bytes.length; i += 2) data.getUint16(i, endian),
    ]);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return String.fromCharCodes([
      for (final byte in bytes)
        byte >= 0x80 && byte < 0xA0 ? _windows1252[byte - 0x80] : byte,
    ]);
  }
}

/// `null` khi không phải UTF-16. Tệp không có BOM thì nhìn vị trí các byte 0:
/// chữ Latin và dấu cách trong UTF-16 luôn có một byte 0.
Endian? _utf16Endian(Uint8List bytes) {
  if (bytes.length >= 2) {
    if (bytes[0] == 0xFF && bytes[1] == 0xFE) return Endian.little;
    if (bytes[0] == 0xFE && bytes[1] == 0xFF) return Endian.big;
  }
  var even = 0;
  var odd = 0;
  for (var i = 0; i < bytes.length; i++) {
    if (bytes[i] == 0) i.isEven ? even++ : odd++;
  }
  // Ít nhất một phần tư số ký tự là Latin, và byte 0 dồn về một phía.
  if ((even + odd) * 8 < bytes.length) return null;
  if (odd > even * 10) return Endian.little;
  if (even > odd * 10) return Endian.big;
  return null;
}

/// Các byte 0x80–0x9F; năm byte không dùng giữ nguyên là ký tự điều khiển.
const _windows1252 = [
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
];
