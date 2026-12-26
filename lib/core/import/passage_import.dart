import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/passage.dart';
import '../../domain/reading_time.dart';
import 'docx_import.dart';
import 'import_file.dart';
import 'import_io.dart';
import 'office_file.dart';
import 'txt_import.dart';

/// Đuôi tệp chọn được cho đoạn văn. Không đọc được .doc và .xls, nhưng phải chọn
/// được thì app mới hướng dẫn cách chuyển.
const _passageExtensions = ['txt', 'docx', 'doc', 'xls'];

typedef ImportedPassage = ({String text, int wordCount});

final pickPassageFileProvider = Provider<PickImportFile>(
  (ref) =>
      () => pickImportFile(_passageExtensions),
);

/// Đọc [file] trong isolate riêng rồi xoá bản sao tạm. Ném [ImportException]
/// khi không dùng được.
Future<ImportedPassage> readPassageFile(ImportFile file) => Isolate.run(() {
  final text = readAndDelete(file, (source) => _readText(source, file));
  final wordCount = countLessonWords(text);
  if (wordCount == 0) throw const ImportException(ImportFailure.empty);
  if (wordCount > maxPassageWords) {
    throw ImportException(ImportFailure.tooLong, wordCount: wordCount);
  }
  return (text: text, wordCount: wordCount);
});

String _readText(File source, ImportFile file) {
  final head = readHead(source);
  if (head.isEmpty) throw const ImportException(ImportFailure.empty);
  final extension = file.extension;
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
  return isDocx
      ? parseDocx(readOfficeBytes(source))
      : normalizeImportedText(readText(source, head));
}
