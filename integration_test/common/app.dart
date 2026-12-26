import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/device/notification_permission.dart';
import 'package:listening_studio/core/device/share_sheet.dart';
import 'package:listening_studio/core/import/dialogue_import.dart';
import 'package:listening_studio/core/import/dictionary_csv.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/import/import_io.dart';
import 'package:listening_studio/core/import/opened_files.dart';
import 'package:listening_studio/core/import/passage_import.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Gọi đầu tiên trong `main` của mọi tệp, trước `testWidgets`. Mặc định của
/// integration test là không giới hạn, một test treo sẽ giữ máy ảo mãi.
void initIntegrationTest() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().defaultTestTimeout =
      const Timeout(Duration(minutes: 3));
}

/// Gỡ app khỏi màn hình rồi mới đóng DB. Đóng khi app còn mở sẽ treo:
/// Riverpod tạm dừng stream của màn bị che, còn Drift chờ mọi nơi nghe stream
/// nhận được tín hiệu đóng.
Future<void> closeApp(WidgetTester tester) async {
  final container = ProviderScope.containerOf(tester.element(find.byType(App)));
  final db = container.read(appDatabaseProvider);
  await tester.pumpWidget(const SizedBox.shrink());
  await db.close();
}

/// Mở app cho một integration test với DB trong bộ nhớ, hoặc với
/// [openConnection]. Gọi lần nữa là khởi động lại app: trạng thái cũ bị bỏ và
/// DB cũ đã đóng. Mặc định đã qua phần giới thiệu nên vào thẳng Thư viện.
Future<void> openApp(
  WidgetTester tester, {
  QueryExecutor Function() openConnection = NativeDatabase.memory,
  UiPreferences preferences = const _OnboardedPreferences(),
  VoicePackDownloads downloads = const StaticDownloads(),
  ResolveTtsBackend? ttsBackends,
  LoadModelManifest? loadManifest,
  PickImportFile? pickFile,
  PickImportFile? pickDialogueFile,
  PickImportFile? pickDictionaryFile,
  Stream<ImportFile>? openedFiles,
  OpenShareSheet? shareSheet,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final db = AppDatabase(openConnection());
  // Thư mục riêng: lần tạo bài nào cũng dọn bài nghe không có trong DB.
  final support = await getApplicationSupportDirectory();
  final audioStore = ProjectAudioStore(
    Directory('${support.path}/project_audio_test'),
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uiPreferencesProvider.overrideWithValue(preferences),
        voicePackDownloadsProvider.overrideWithValue(downloads),
        projectAudioStoreProvider.overrideWith((ref) => audioStore),
        if (ttsBackends != null)
          ttsBackendsProvider.overrideWithValue(ttsBackends),
        if (loadManifest != null)
          loadModelManifestProvider.overrideWithValue(loadManifest),
        if (pickFile != null)
          pickPassageFileProvider.overrideWithValue(pickFile),
        if (pickDialogueFile != null)
          pickDialogueFileProvider.overrideWithValue(pickDialogueFile),
        if (pickDictionaryFile != null)
          pickDictionaryFileProvider.overrideWithValue(pickDictionaryFile),
        if (openedFiles != null)
          openedFilesProvider.overrideWithValue(openedFiles),
        if (shareSheet != null)
          shareSheetProvider.overrideWithValue(shareSheet),
        // Hộp thoại của hệ điều hành che app và test không bấm được.
        requestNotificationPermissionProvider.overrideWithValue(() async {}),
      ],
      child: const App(),
    ),
  );
  final container = ProviderScope.containerOf(tester.element(find.byType(App)));
  addTearDown(() async {
    // Test hỏng giữa chừng thì app còn mở, xem [closeApp].
    container.dispose();
    await db.close();
    if (audioStore.root.existsSync()) {
      audioStore.root.deleteSync(recursive: true);
    }
  });
  await tester.pumpAndSettle();
  // Thư viện đọc DB xong thì vẽ thêm một lần.
  await tester.pump(const Duration(milliseconds: 300));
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

/// Máy đã có [installed] và không tải gì.
class StaticDownloads implements VoicePackDownloads {
  const StaticDownloads([this.installed = const {}]);

  @override
  final Set<VoicePack> installed;

  @override
  VoicePackStatus get status =>
      installed.isEmpty ? const VoicePackMissing() : const VoicePackReady();

  @override
  Stream<VoicePackStatus> get changes => const Stream.empty();

  @override
  VoicePack? get defaultPack => installed.firstOrNull;

  @override
  ModelPackage? installedPackage(VoicePack pack) => installed.contains(pack)
      ? ModelPackage.fromJson({
          'id': pack.modelId,
          'version': '1',
          'url': 'https://example.com/${pack.modelId}.zip',
          'sha256': '0' * 64,
          'size': 1,
          'voices': const <Object?>[],
        })
      : null;

  @override
  Future<Map<VoicePack, int>> sizes() async => const {};

  @override
  Future<void> setDefault(VoicePack pack) async {}

  @override
  Future<void> remove(VoicePack pack) async {}

  @override
  set releaseModel(Future<void> Function()? release) {}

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
