import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/character_avatar.dart';
import '../../ui/stale_mark.dart';
import '../voices/voice_tile.dart';
import 'project_voices.dart';

/// Thẻ người đọc của đoạn văn, chạm để đổi giọng.
class NarratorCard extends ConsumerWidget {
  const NarratorCard(this.projectId, {required this.onTap, super.key});

  final int projectId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reader = ref
        .watch(projectVoicesProvider(projectId))
        .value
        ?.readers
        .firstOrNull;
    final voice = reader?.spoken;
    final radius = BorderRadius.circular(AppRadius.button);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppElevation.of(context).card,
      ),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: AppColors.of(context).cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                CharacterAvatar(
                  name: voice?.name ?? l10n.castVoicesNarrator,
                  colorIndex: 1,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.castVoicesNarratorVoice(
                          voice?.name ?? l10n.castVoicesNone,
                        ),
                        style: theme.textTheme.labelMedium,
                      ),
                      if (voice != null)
                        Text(
                          voice.detail(l10n),
                          style: theme.textTheme.bodySmall!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (reader?.isStale ?? false)
                        StaleMark(l10n.audioStatusStale),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
