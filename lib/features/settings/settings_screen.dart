import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/flavor.dart';
import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';

/// Tab Cài đặt. US-36 thay bằng các mục cài đặt.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      title: l10n.settingsTitle,
      background: AppBackgrounds.of(context).purple,
      body: EmptyState(
        icon: Icons.tune,
        title: l10n.settingsEmptyTitle,
        message: l10n.settingsEmptyMessage,
        action: ref.watch(flavorProvider) == Flavor.dev
            ? Column(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.sm,
                children: [
                  for (final (label, route) in [
                    (l10n.devComponentsOpen, AppRoutes.devComponents),
                    (l10n.devDatabaseOpen, AppRoutes.devDatabase),
                    (l10n.devTtsOpen, AppRoutes.devTts),
                  ])
                    AppButton(
                      label: label,
                      variant: AppButtonVariant.outline,
                      onPressed: () => context.push(route),
                    ),
                ],
              )
            : null,
      ),
    );
  }
}
