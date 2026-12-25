import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/tts/tts_voices.dart';
import '../domain/project.dart';

/// Cờ giao diện nhỏ, đọc được ngay lúc dựng khung hình đầu tiên. Dữ liệu nghiệp
/// vụ nằm trong Drift, không đặt ở đây.
abstract interface class UiPreferences {
  /// Giáo viên đã bấm "Để sau" ở màn chọn gói giọng.
  bool get voicePackPostponed;
  Future<void> postponeVoicePack();

  /// Bộ lọc dùng lần trước ở màn Giọng đọc.
  VoiceFilter get voiceFilter;
  Future<void> saveVoiceFilter(VoiceFilter filter);
}

class StoredUiPreferences implements UiPreferences {
  StoredUiPreferences._(this._preferences);

  static const _postponedKey = 'voice_pack_postponed';
  static const _accentKey = 'voice_filter_accent';
  static const _genderKey = 'voice_filter_gender';

  final SharedPreferencesWithCache _preferences;

  static Future<StoredUiPreferences> load() async => StoredUiPreferences._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {_postponedKey, _accentKey, _genderKey},
      ),
    ),
  );

  @override
  bool get voicePackPostponed => _preferences.getBool(_postponedKey) ?? false;

  @override
  Future<void> postponeVoicePack() => _preferences.setBool(_postponedKey, true);

  @override
  VoiceFilter get voiceFilter => VoiceFilter(
    accent: Accent.values.asNameMap()[_preferences.getString(_accentKey)],
    gender: VoiceGender.values.asNameMap()[_preferences.getString(_genderKey)],
  );

  @override
  Future<void> saveVoiceFilter(VoiceFilter filter) async {
    await _save(_accentKey, filter.accent);
    await _save(_genderKey, filter.gender);
  }

  Future<void> _save(String key, Enum? value) => value == null
      ? _preferences.remove(key)
      : _preferences.setString(key, value.name);
}

/// `main` nạp xong rồi mới mở app, để màn đầu tiên không bị nháy.
final uiPreferencesProvider = Provider<UiPreferences>(
  (ref) => throw UnimplementedError(),
);
