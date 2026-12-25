import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cờ giao diện nhỏ, đọc được ngay lúc dựng khung hình đầu tiên. Dữ liệu nghiệp
/// vụ nằm trong Drift, không đặt ở đây.
abstract interface class UiPreferences {
  /// Giáo viên đã bấm "Để sau" ở màn chọn gói giọng.
  bool get voicePackPostponed;
  Future<void> postponeVoicePack();
}

class StoredUiPreferences implements UiPreferences {
  StoredUiPreferences._(this._preferences);

  static const _postponedKey = 'voice_pack_postponed';

  final SharedPreferencesWithCache _preferences;

  static Future<StoredUiPreferences> load() async => StoredUiPreferences._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {_postponedKey},
      ),
    ),
  );

  @override
  bool get voicePackPostponed => _preferences.getBool(_postponedKey) ?? false;

  @override
  Future<void> postponeVoicePack() => _preferences.setBool(_postponedKey, true);
}

/// `main` nạp xong rồi mới mở app, để màn đầu tiên không bị nháy.
final uiPreferencesProvider = Provider<UiPreferences>(
  (ref) => throw UnimplementedError(),
);
