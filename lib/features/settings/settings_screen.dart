import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/flavor.dart';
import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/tab_page.dart';

/// Tab Cài đặt. US-36 thêm các nhóm cài đặt còn lại.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final radius = BorderRadius.circular(AppRadius.card);
    return TabPage(
      title: l10n.settingsTitle,
      background: AppBackgrounds.of(context).purple,
      centerBody: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: AppElevation.of(context).card,
            ),
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: AppColors.of(context).cardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.graphic_eq),
                    title: Text(l10n.packsTitle),
                    subtitle: Text(l10n.packsSubtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.manageVoicePacks),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(l10n.dictionaryTitle),
                    subtitle: Text(l10n.dictionarySubtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.dictionary),
                  ),
                ],
              ),
            ),
          ),
          if (ref.watch(flavorProvider) == Flavor.dev)
            for (final (label, route) in [
              (l10n.devComponentsOpen, AppRoutes.devComponents),
              (l10n.devDatabaseOpen, AppRoutes.devDatabase),
              (l10n.devTtsOpen, AppRoutes.devTts),
              (l10n.devTextPrepOpen, AppRoutes.devTextPrep),
            ])
              AppButton(
                label: label,
                variant: AppButtonVariant.outline,
                onPressed: () => context.push(route),
              ),
        ],
      ),
    );
  }
}
