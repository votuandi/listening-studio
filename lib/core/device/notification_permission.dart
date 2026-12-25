import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hỏi quyền hiện thông báo tiến trình tải, nếu chưa có. Hệ điều hành tự bỏ
/// qua khi người dùng đã từ chối.
final requestNotificationPermissionProvider = Provider<Future<void> Function()>(
  (ref) => _requestPermission,
);

Future<void> _requestPermission() async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  final permissions = FileDownloader().permissions;
  const type = PermissionType.notifications;
  if (await permissions.status(type) == PermissionStatus.granted) return;
  await permissions.request(type);
}
