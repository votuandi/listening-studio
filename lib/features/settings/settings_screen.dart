import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';

/// Tab Cài đặt. US-36 thay bằng các mục cài đặt.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      title: l10n.settingsTitle,
      background: AppBackgrounds.of(context).purple,
      body: EmptyState(
        icon: Icons.tune,
        title: l10n.settingsEmptyTitle,
        message: l10n.settingsEmptyMessage,
      ),
    );
  }
}
