import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

const _namespace =
    'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
    'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"';

/// Tệp .docx tối thiểu với [body] là phần trong `<w:body>`.
Uint8List docx(
  String body, {
  String? numbering,
  String? styles,
  String? password,
}) => zip({
  'word/document.xml':
      '<w:document $_namespace><w:body>$body</w:body></w:document>',
  if (numbering != null)
    'word/numbering.xml': '<w:numbering $_namespace>$numbering</w:numbering>',
  if (styles != null)
    'word/styles.xml': '<w:styles $_namespace>$styles</w:styles>',
}, password: password);

Uint8List zip(Map<String, String> parts, {String? password}) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in parts.entries) {
    archive.add(ArchiveFile.bytes(key, utf8.encode(value)));
  }
  return ZipEncoder(password: password).encodeBytes(archive);
}

/// Đoạn văn có một run.
String p(String text, {String properties = ''}) =>
    '<w:p><w:pPr>$properties</w:pPr><w:r><w:t>$text</w:t></w:r></w:p>';

/// Tệp OLE (định dạng Office 97–2003) tối giản, chỉ có một mục tên [entry].
Uint8List ole(String entry) {
  final bytes = Uint8List(1024)
    ..setAll(0, [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]);
  final data = ByteData.sublistView(bytes);
  for (final (i, unit) in entry.codeUnits.indexed) {
    data.setUint16(512 + i * 2, unit, Endian.little);
  }
  return bytes;
}
