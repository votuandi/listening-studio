import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Bản sao tạm trong máy của tệp giáo viên chọn; đọc xong thì xoá.
class ImportFile {
  const ImportFile({required this.path, required this.name});

  final String path;

  /// Tên gốc, có đuôi.
  final String name;

  /// Tên bỏ đuôi, dùng làm tiêu đề bài mới. Rỗng khi tệp không có tên.
  String get title => p.basenameWithoutExtension(name.trim()).trim();
}

enum ImportFailure {
  tooLarge,
  tooLong,
  empty,
  passwordProtected,

  /// Word 97–2003.
  unsupportedDoc,

  /// Excel 97–2003.
  unsupportedXls,

  /// Bảng tính có quá nhiều dòng.
  tooManyRows,
  unreadable,
}

/// Không chứa tên hay nội dung tệp, để ghi log được.
class ImportException implements Exception {
  const ImportException(
    this.failure, {
    this.wordCount,
    this.maxMegabytes,
    this.cause,
  });

  /// Lỗi khác làm tệp không đọc được. Chỉ giữ tên kiểu của [error], vì thông
  /// báo của nó có thể chứa đường dẫn hoặc nội dung tệp.
  ImportException.unreadable(Object error)
    : this(ImportFailure.unreadable, cause: '${error.runtimeType}');

  final ImportFailure failure;

  /// Chỉ có với [ImportFailure.tooLong].
  final int? wordCount;

  /// Chỉ có với [ImportFailure.tooLarge].
  final int? maxMegabytes;

  /// Tên kiểu của lỗi gốc, để ghi log.
  final String? cause;

  @override
  String toString() => 'ImportException(${[failure.name, ?cause].join(', ')})';
}

enum ImportSource { picker, openedFile }

/// Ghi lỗi import vào log của hệ điều hành, có cả ở bản phát hành. Lỗi không
/// phải [ImportException] chỉ ghi tên kiểu: thông báo của nó có thể chứa nội
/// dung, ví dụ lỗi SQLite in cả tham số câu lệnh.
void logImportError(ImportSource source, Object error) {
  final detail = error is ImportException ? error : error.runtimeType;
  debugPrint('Import failed (${source.name}): $detail');
}
