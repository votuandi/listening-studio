import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// RAM hệ điều hành báo, tính bằng MB. `null` khi không đọc được.
final deviceRamMbProvider = FutureProvider<int?>((ref) async {
  final plugin = DeviceInfoPlugin();
  try {
    if (Platform.isAndroid) return (await plugin.androidInfo).physicalRamSize;
    if (Platform.isIOS) return (await plugin.iosInfo).physicalRamSize;
  } on Exception {
    // Không biết RAM thì chỉ mất nhãn gợi ý, vẫn chọn gói được.
  }
  return null;
});
