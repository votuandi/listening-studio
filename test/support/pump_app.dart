import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:listening_studio/app/theme/app_theme.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/device/notification_permission.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'test_database.dart';

/// Mở cả app với theme, router và l10n thật, DB trong bộ nhớ. Mặc định đã qua
/// phần giới thiệu nên vào thẳng Thư viện; truyền [preferences] để đổi.
Future<void> pumpApp(
  WidgetTester tester, {
  Flavor flavor = Flavor.prod,
  List<Override>? databaseOverrides,
  UiPreferences? preferences,
  VoicePackDownloads? downloads,
  LoadModelManifest loadManifest = _noManifest,
  Future<void> Function()? askNotificationPermission,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      // Gọi lần nữa trong một test là khởi động lại app.
      key: UniqueKey(),
      overrides: [
        flavorProvider.overrideWithValue(flavor),
        uiPreferencesProvider.overrideWithValue(
          preferences ?? FakeUiPreferences(voicePackPostponed: true),
        ),
        voicePackDownloadsProvider.overrideWithValue(
          downloads ?? FakeVoicePackDownloads(),
        ),
        loadModelManifestProvider.overrideWithValue(loadManifest),
        requestNotificationPermissionProvider.overrideWithValue(
          askNotificationPermission ?? () async {},
        ),
        ...databaseOverrides ?? testDatabaseOverrides(),
        ...overrides,
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<ModelManifest> _noManifest() async => const ModelManifest([]);

/// Mở một widget dùng chung với theme và l10n thật.
Future<void> pumpWithTheme(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

/// Đổi khổ màn hình (dp) và cỡ chữ hệ thống cho một test.
void setScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
