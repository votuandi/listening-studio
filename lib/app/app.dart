import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/import/opened_file_importer.dart';
import '../features/render/render_notices.dart';
import '../features/voice_packs/voice_pack_notices.dart';
import '../l10n/generated/app_localizations.dart';
import 'flavor.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: ref.watch(flavorProvider).appName,
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => VoicePackNotices(
        child: RenderNotices(child: OpenedFileImporter(child: child!)),
      ),
    );
  }
}
