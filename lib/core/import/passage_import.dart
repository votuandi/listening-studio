import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/passage.dart';
import '../../domain/project_summary.dart';
import 'import_file.dart';
import 'txt_import.dart';

const maxImportBytes = 1024 * 1024;

/// Đuôi tệp chọn được cho đoạn văn.
const _passageExtensions = ['txt'];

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
  } on PlatformException {
    // Thông báo của hệ điều hành có thể chứa tên tệp nên không giữ lại.
  }
  throw const ImportException(ImportFailure.unreadable);
}

/// Đọc [file] trong isolate riêng rồi xoá bản sao tạm. Ném [ImportException]
/// khi không dùng được.
Future<ImportedPassage> readPassageFile(ImportFile file) {
  final path = file.path;
  return Isolate.run(() => _read(File(path)));
}

ImportedPassage _read(File file) {
  final Uint8List bytes;
  try {
    if (file.lengthSync() > maxImportBytes) {
      throw const ImportException(ImportFailure.tooLarge);
    }
    bytes = file.readAsBytesSync();
  } on FileSystemException {
    throw const ImportException(ImportFailure.unreadable);
  } finally {
    try {
      file.deleteSync();
    } on FileSystemException {
      // Nằm trong thư mục tạm, hệ điều hành sẽ dọn.
    }
  }
  final text = parseTxt(bytes);
  if (text == null) throw const ImportException(ImportFailure.unreadable);
  final wordCount = countWords(text);
  if (wordCount == 0) throw const ImportException(ImportFailure.empty);
  if (wordCount > maxPassageWords) {
    throw ImportException(ImportFailure.tooLong, wordCount: wordCount);
  }
  return (text: text, wordCount: wordCount);
}
