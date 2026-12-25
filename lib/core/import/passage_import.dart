import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../domain/passage.dart';
import '../../domain/project_summary.dart';
import 'docx_import.dart';
import 'import_file.dart';
import 'txt_import.dart';

const _megabyte = 1024 * 1024;
const maxTxtBytes = _megabyte;

/// Tệp Word có ảnh nên thường lớn hơn nhiều so với phần chữ.
const maxDocxBytes = 20 * _megabyte;

/// Đuôi tệp chọn được cho đoạn văn. Không đọc được .doc và .xls, nhưng phải chọn
/// được thì app mới hướng dẫn cách chuyển.
const _passageExtensions = ['txt', 'docx', 'doc', 'xls'];

/// Các byte đầu của PDF, RTF, PNG, JPEG: không phải chữ của bài, dù có tệp chỉ
/// gồm ký tự in được.
const _notTextSignatures = ['%PDF-', r'{\rtf', '\x89PNG', '\xFF\xD8\xFF'];

typedef ImportedPassage = ({String text, int wordCount});

/// Mở trình chọn tệp của hệ thống; `null` khi giáo viên huỷ. Ném
/// [ImportException] khi không lấy được tệp.
typedef PickImportFile = Future<ImportFile?> Function();

final pickPassageFileProvider = Provider<PickImportFile>(
  (ref) => _pickPassageFile,
);

Future<ImportFile?> _pickPassageFile() async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _passageExtensions,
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

/// Đọc [file] trong isolate riêng rồi xoá bản sao tạm. Ném [ImportException]
/// khi không dùng được.
Future<ImportedPassage> readPassageFile(ImportFile file) {
  final ImportFile(:path, :name) = file;
  return Isolate.run(() => _read(File(path), name));
}

ImportedPassage _read(File file, String name) {
  final String text;
  try {
    text = _readText(file, name);
  } on ImportException {
    rethrow;
  } on Object catch (error) {
    throw ImportException.unreadable(error);
  } finally {
    try {
      file.deleteSync();
    } on FileSystemException {
      // Nằm trong thư mục tạm, hệ điều hành sẽ dọn.
    }
  }
  final wordCount = countWords(text);
  if (wordCount == 0) throw const ImportException(ImportFailure.empty);
  if (wordCount > maxPassageWords) {
    throw ImportException(ImportFailure.tooLong, wordCount: wordCount);
  }
  return (text: text, wordCount: wordCount);
}

String _readText(File file, String name) {
  final head = _readHead(file);
  if (head.isEmpty) throw const ImportException(ImportFailure.empty);
  final extension = p.extension(name.trim()).toLowerCase();
  if (extension == '.xls') {
    throw const ImportException(ImportFailure.unsupportedXls);
  }
  // Có tệp Word mới mang đuôi .doc; tệp đó đọc được.
  if (extension == '.doc' && !looksLikeZip(head)) {
    throw const ImportException(ImportFailure.unsupportedDoc);
  }
  // App khác có thể gửi tệp Word mà không kèm đuôi.
  final isDocx =
      extension == '.docx' || looksLikeZip(head) || looksLikeOle(head);
  if (!isDocx && _notTextSignatures.any(latin1.decode(head).startsWith)) {
    throw const ImportException(ImportFailure.unreadable);
  }
  final maxBytes = isDocx ? maxDocxBytes : maxTxtBytes;
  if (file.lengthSync() > maxBytes) {
    throw ImportException(
      ImportFailure.tooLarge,
      maxMegabytes: maxBytes ~/ _megabyte,
    );
  }
  final bytes = file.readAsBytesSync();
  if (isDocx) return parseDocx(bytes);
  return parseTxt(bytes) ??
      (throw const ImportException(ImportFailure.unreadable));
}

Uint8List _readHead(File file) {
  final input = file.openSync();
  try {
    return input.readSync(8);
  } finally {
    input.closeSync();
  }
}
