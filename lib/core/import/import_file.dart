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

enum ImportFailure { tooLarge, tooLong, empty, passwordProtected, unreadable }

/// Không chứa tên hay nội dung tệp, để ghi log được.
class ImportException implements Exception {
  const ImportException(this.failure, {this.wordCount, this.maxMegabytes});

  final ImportFailure failure;

  /// Chỉ có với [ImportFailure.tooLong].
  final int? wordCount;

  /// Chỉ có với [ImportFailure.tooLarge].
  final int? maxMegabytes;

  @override
  String toString() => 'ImportException(${failure.name})';
}
