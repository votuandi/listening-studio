import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml_events.dart';

import 'import_file.dart';

/// Tệp .doc, .xls cũ và tệp .docx đặt mật khẩu đều là OLE Compound File.
const _oleSignature = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
const _zipSignature = [0x50, 0x4B, 0x03, 0x04];

/// Nhận theo các byte đầu: Office mới, chưa đặt mật khẩu.
bool looksLikeZip(Uint8List head) => _startsWith(head, _zipSignature);

/// Nhận theo các byte đầu: Office 97–2003, hoặc Office mới đặt mật khẩu.
bool looksLikeOle(Uint8List head) => _startsWith(head, _oleSignature);

bool _startsWith(Uint8List bytes, List<int> signature) {
  if (bytes.length < signature.length) return false;
  for (final (i, byte) in signature.indexed) {
    if (bytes[i] != byte) return false;
  }
  return true;
}

/// Loại tệp OLE, theo tên các mục trong thư mục của nó.
ImportFailure oleFailure(Uint8List bytes) {
  if (_hasOleEntry(bytes, 'EncryptedPackage')) {
    return ImportFailure.passwordProtected;
  }
  if (_hasOleEntry(bytes, 'WordDocument')) return ImportFailure.unsupportedDoc;
  // Excel 5 và 95 đặt tên mục là `Book`.
  if (_hasOleEntry(bytes, 'Workbook') || _hasOleEntry(bytes, 'Book')) {
    return ImportFailure.unsupportedXls;
  }
  return ImportFailure.unreadable;
}

/// Mỗi mục dài 128 byte và bắt đầu bằng tên viết theo UTF-16 LE, kết thúc bằng
/// ký tự 0.
bool _hasOleEntry(Uint8List bytes, String entryName) {
  final name = '$entryName\x00';
  final data = ByteData.sublistView(bytes);
  for (var entry = 0; entry + 128 <= bytes.length; entry += 128) {
    var i = 0;
    while (i < name.length &&
        data.getUint16(entry + i * 2, Endian.little) == name.codeUnitAt(i)) {
      i++;
    }
    if (i == name.length) return true;
  }
  return false;
}

/// Các phần của tệp Office mà [limitOf] trả về kích thước tối đa sau giải nén;
/// phần trả về null thì bỏ qua. Mọi phần cộng lại không quá [maxTotal] byte.
///
/// Đi qua mục lục thay vì dùng `ZipDecoder`: lớp đó giải nén ngay các mục khai
/// là symlink, trước khi kiểm được kích thước.
Map<String, String> readZipParts(
  Uint8List bytes,
  int? Function(String name) limitOf, {
  int? maxTotal,
}) {
  final parts = <String, String>{};
  final names = <String>{};
  var total = 0;
  for (final header in ZipDirectory().headers(InputMemoryStream(bytes))) {
    // OOXML cấm trùng tên. Hàng nghìn mục cùng tên sẽ bị giải nén lần lượt.
    if (!names.add(header.filename)) {
      throw const ImportException(ImportFailure.unreadable);
    }
    final limit = limitOf(header.filename);
    if (limit == null) continue;
    final file = header.file!
      ..verify = true
      ..throwOnError = true;
    // `decompress` dừng khi vượt kích thước đã khai; số âm là không giới hạn.
    if (file.uncompressedSize < 0 ||
        file.uncompressedSize > limit ||
        !const {
          CompressionType.none,
          CompressionType.deflate,
        }.contains(file.compressionMethod)) {
      throw const ImportException(ImportFailure.unreadable);
    }
    total += file.uncompressedSize;
    if (maxTotal != null && total > maxTotal) {
      throw const ImportException(ImportFailure.unreadable);
    }
    final output = OutputMemoryStream();
    file.decompress(output);
    parts[header.filename] = utf8.decode(output.getBytes());
  }
  return parts;
}

/// Chạy [parse] trên dữ liệu không tin cậy: mọi lỗi của thư viện zip và XML quy
/// về [ImportException], tệp OLE được nhận diện trước.
T parseOffice<T>(Uint8List bytes, T Function() parse) {
  try {
    if (looksLikeOle(bytes)) throw ImportException(oleFailure(bytes));
    return parse();
  } on ImportException {
    rethrow;
  } on ArchivePasswordException {
    throw const ImportException(ImportFailure.passwordProtected);
  } on Object catch (error) {
    // Zip và XML hỏng ném cả RangeError, StateError, StackOverflowError.
    throw ImportException.unreadable(error);
  }
}

/// Đọc tuần tự một phần XML của tệp Office. OOXML cấm DTD, chỉ tệp cố ý mới có.
Iterable<XmlEvent> officeXmlEvents(String xml) =>
    parseEvents(xml, validateNesting: true, validateDocument: true).map(
      (event) => event is XmlDoctypeEvent
          ? throw const ImportException(ImportFailure.unreadable)
          : event,
    );
