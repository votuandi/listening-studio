import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/dialogue_import.dart';
import 'csv_import.dart';
import 'import_file.dart';
import 'import_io.dart';
import 'office_file.dart';
import 'xlsx_import.dart';

/// Đuôi tệp chọn được cho hội thoại. Không đọc được .xls, nhưng phải chọn được
/// thì app mới hướng dẫn cách chuyển.
const _dialogueExtensions = ['xlsx', 'csv', 'xls'];

final pickDialogueFileProvider = Provider<PickImportFile>(
  (ref) =>
      () => pickImportFile(_dialogueExtensions),
);

/// [file] là bảng hội thoại chứ không phải đoạn văn. App khác có thể gửi tệp
/// Excel mà không kèm đuôi.
Future<bool> isDialogueFile(ImportFile file) => Isolate.run(() {
  if (const {'.xlsx', '.csv'}.contains(file.extension)) return true;
  if (const {'.docx', '.doc'}.contains(file.extension)) return false;
  try {
    final source = File(file.path);
    return looksLikeZip(readHead(source)) && isXlsx(readOfficeBytes(source));
  } on Object {
    // Trình đọc sẽ báo lỗi cho giáo viên.
    return false;
  }
});

/// Các sheet có chữ của [file], ít nhất một. Đọc trong isolate riêng rồi xoá bản
/// sao tạm. Ném [ImportException] khi không dùng được.
Future<List<ImportSheet>> readDialogueFile(ImportFile file) => Isolate.run(() {
  final sheets = readAndDelete(file, (source) => _readSheets(source, file));
  if (sheets.isEmpty) throw const ImportException(ImportFailure.empty);
  return sheets;
});

List<ImportSheet> _readSheets(File source, ImportFile file) {
  final head = readHead(source);
  if (head.isEmpty) throw const ImportException(ImportFailure.empty);
  if (looksLikeZip(head) || looksLikeOle(head) || file.extension == '.xlsx') {
    return parseXlsx(readOfficeBytes(source));
  }
  // Có phần mềm xuất HTML mang đuôi .xls; Excel mở và lưu lại được.
  if (file.extension == '.xls') {
    throw const ImportException(ImportFailure.unsupportedXls);
  }
  return [?parseCsv(readText(source, head))];
}
