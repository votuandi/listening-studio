import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bản cài đang chạy. Tên hiển thị khớp với `appName` trong
/// `android/app/build.gradle.kts` và `APP_DISPLAY_NAME` trong project iOS.
enum Flavor {
  dev('Listening Studio (dev)'),
  prod('Listening Studio');

  const Flavor(this.appName);

  final String appName;

  /// Tên lạ hoặc thiếu được coi là prod để không lộ công cụ dev ra bản phát hành.
  static Flavor fromName(String? name) => name == dev.name ? dev : prod;
}

final flavorProvider = Provider<Flavor>((ref) => Flavor.fromName(appFlavor));
