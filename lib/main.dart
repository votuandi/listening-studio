import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/ui_preferences.dart';
import 'core/models/model_manifest.dart';
import 'core/models/open_voice_pack_downloads.dart';
import 'core/models/voice_pack_status.dart';
import 'l10n/generated/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(AppLocalizations.supportedLocales.first);
  final (preferences, downloads) = await (
    StoredUiPreferences.load(),
    openVoicePackDownloads(
      labels: (
        notification: l10n.voicePackNotification,
        cancel: l10n.actionCancel,
        pause: l10n.voicePackPause,
        resume: l10n.voicePackResume,
      ),
      loadManifest: loadModelManifest,
    ),
  ).wait;
  runApp(
    ProviderScope(
      overrides: [
        uiPreferencesProvider.overrideWithValue(preferences),
        voicePackDownloadsProvider.overrideWithValue(downloads),
      ],
      child: const App(),
    ),
  );
}
