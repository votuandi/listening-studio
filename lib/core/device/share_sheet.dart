import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

/// Mở share sheet của hệ thống cho tệp ở [path], xong khi giáo viên đã chọn nơi
/// gửi hoặc đóng bảng. Android gửi một bản sao nên xoá tệp gốc được ngay.
///
/// Android không có sẵn lựa chọn lưu tệp vào máy; `MainActivity.kt` thêm mục
/// "Lưu vào Tệp" vào bảng, mở `SaveFileActivity.kt`.
typedef OpenShareSheet = Future<void> Function(
  String path, {
  required String mimeType,
});

final shareSheetProvider = Provider<OpenShareSheet>(
  (ref) => (path, {required mimeType}) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(path, mimeType: mimeType)]),
    );
  },
);

/// Ghi [bytes] ra tệp tạm tên [name], mở [open] cho nó rồi xoá. Trả về false khi
/// không làm được.
Future<bool> shareTemporaryFile(
  OpenShareSheet open,
  String name,
  List<int> bytes, {
  required String mimeType,
}) async {
  Directory? directory;
  try {
    directory = await Directory.systemTemp.createTemp('share');
    final file = File(p.join(directory.path, name));
    await file.writeAsBytes(bytes);
    await open(file.path, mimeType: mimeType);
    return true;
  } on Exception catch (error) {
    // Thông báo của lỗi có đường dẫn trong máy nên chỉ ghi tên kiểu.
    debugPrint('Share failed: ${error.runtimeType}');
    return false;
  } finally {
    try {
      await directory?.delete(recursive: true);
    } on FileSystemException {
      // Nằm trong thư mục tạm, hệ điều hành sẽ dọn.
    }
  }
}
