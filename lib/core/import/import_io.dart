import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import 'import_file.dart';
import 'txt_import.dart';

/// Phần dùng chung khi chọn và đọc tệp đoạn văn, hội thoại.

const _megabyte = 1024 * 1024;

/// Giới hạn của tệp chỉ có chữ: .txt, .csv.
const maxTextFileBytes = _megabyte;

/// Tệp Office có ảnh nên thường lớn hơn nhiều so với phần chữ.
const maxOfficeFileBytes = 20 * _megabyte;

/// Các byte đầu của PDF, RTF, PNG, JPEG: không phải chữ của bài, dù có tệp chỉ
/// gồm ký tự in được.
const _notTextSignatures = ['%PDF-', r'{\rtf', '\x89PNG', '\xFF\xD8\xFF'];

/// Mở trình chọn tệp của hệ thống; `null` khi giáo viên huỷ. Ném
/// [ImportException] khi không lấy được tệp.
typedef PickImportFile = Future<ImportFile?> Function();

Future<ImportFile?> pickImportFile(List<String> extensions) async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (file == null) return null;
    if (file.path case final path?) {
      return ImportFile(path: path, name: file.name);
    }
  } on Exception catch (error) {
    throw ImportException.unreadable(error);
  }
  throw const ImportException(ImportFailure.unreadable);
}

extension ImportFileType on ImportFile {
  /// Đuôi viết thường, có dấu chấm; rỗng khi tên không có đuôi.
  String get extension => p.extension(name.trim()).toLowerCase();
}

/// Đọc [file] bằng [read] rồi xoá bản sao tạm. Mọi lỗi thành [ImportException].
T readAndDelete<T>(ImportFile file, T Function(File file) read) {
  final source = File(file.path);
  try {
    return read(source);
  } on ImportException {
    rethrow;
  } on Object catch (error) {
    throw ImportException.unreadable(error);
  } finally {
    try {
      source.deleteSync();
    } on FileSystemException {
      // Nằm trong thư mục tạm, hệ điều hành sẽ dọn.
    }
  }
}

/// Vài byte đầu, đủ để nhận ra loại tệp.
Uint8List readHead(File file) {
  final input = file.openSync();
  try {
    return input.readSync(8);
  } finally {
    input.closeSync();
  }
}

Uint8List readOfficeBytes(File file) => _readUpTo(file, maxOfficeFileBytes);

/// Chữ chưa chuẩn hoá của một tệp chỉ có chữ, với các byte đầu là [head].
String readText(File file, Uint8List head, {int maxBytes = maxTextFileBytes}) {
  if (_notTextSignatures.any(latin1.decode(head).startsWith)) {
    throw const ImportException(ImportFailure.unreadable);
  }
  return decodeText(_readUpTo(file, maxBytes)) ??
      (throw const ImportException(ImportFailure.unreadable));
}

Uint8List _readUpTo(File file, int maxBytes) {
  if (file.lengthSync() > maxBytes) {
    throw ImportException(
      ImportFailure.tooLarge,
      maxMegabytes: maxBytes ~/ _megabyte,
    );
  }
  return file.readAsBytesSync();
}
