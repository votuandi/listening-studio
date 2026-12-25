import 'dart:io';

import 'package:flutter/services.dart';

/// Phần lưu trữ phải hỏi hệ điều hành. Mã native: `MainActivity.kt` và
/// `AppDelegate.swift`.
abstract interface class DeviceStorage {
  /// Số byte còn trống ở nơi chứa [path], `null` khi không đọc được.
  Future<int?> freeBytes(String path);

  /// Không sao lưu thư mục [path] lên iCloud. Android loại thư mục model bằng
  /// `res/xml/backup_rules.xml` nên không cần gọi.
  Future<void> excludeFromBackup(String path);
}

class NativeDeviceStorage implements DeviceStorage {
  const NativeDeviceStorage();

  static const _channel = MethodChannel('listening_studio/storage');

  @override
  Future<int?> freeBytes(String path) async {
    try {
      return await _channel.invokeMethod<int>('freeBytes', path);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> excludeFromBackup(String path) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<void>('excludeFromBackup', path);
    } on PlatformException {
      // Không được làm app không mở nổi; lần mở sau đặt lại cờ.
    }
  }
}
