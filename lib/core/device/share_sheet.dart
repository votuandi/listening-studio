import 'package:flutter_riverpod/flutter_riverpod.dart';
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
