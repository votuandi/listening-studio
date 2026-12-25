import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/device/notification_permission.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

/// Mở app cho một integration test với DB trong bộ nhớ, hoặc với
/// [openConnection]. Gọi lần nữa là khởi động lại app: trạng thái cũ bị bỏ và
/// DB cũ đã đóng. Mặc định đã qua phần giới thiệu nên vào thẳng Thư viện.
Future<void> openApp(
  WidgetTester tester, {
  QueryExecutor Function() openConnection = NativeDatabase.memory,
  UiPreferences preferences = const _OnboardedPreferences(),
  VoicePackDownloads downloads = const _NoDownloads(),
  ResolveTtsBackend? ttsBackends,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final db = AppDatabase(openConnection());
  addTearDown(db.close);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uiPreferencesProvider.overrideWithValue(preferences),
        voicePackDownloadsProvider.overrideWithValue(downloads),
        if (ttsBackends != null)
          ttsBackendsProvider.overrideWithValue(ttsBackends),
        // Hộp thoại của hệ điều hành che app và test không bấm được.
        requestNotificationPermissionProvider.overrideWithValue(() async {}),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

class _OnboardedPreferences implements UiPreferences {
  const _OnboardedPreferences();

  @override
  bool get voicePackPostponed => true;

  @override
  Future<void> postponeVoicePack() async {}

  @override
  VoiceFilter get voiceFilter => const VoiceFilter();

  @override
  Future<void> saveVoiceFilter(VoiceFilter filter) async {}
}

/// Máy chưa có gói giọng và không tải gì.
class _NoDownloads implements VoicePackDownloads {
  const _NoDownloads();

  @override
  Set<VoicePack> get installed => const {};

  @override
  VoicePackStatus get status => const VoicePackMissing();

  @override
  Stream<VoicePackStatus> get changes => const Stream.empty();

  @override
  Future<void> request(VoicePack pack, {required bool allowMobile}) async {}

  @override
  Future<void> cancelRequest() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> retry() async {}
}
