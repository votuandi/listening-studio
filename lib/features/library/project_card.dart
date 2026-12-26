import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_pill.dart';
import 'library_labels.dart';

extension ProjectTypeIcon on ProjectType {
  IconData get icon => switch (this) {
    ProjectType.passage => Icons.description_outlined,
    ProjectType.dialogue => Icons.people_outline,
  };
}

/// Thẻ một bài: loại, tiêu đề, số liệu, trạng thái audio và lần sửa gần nhất.
class ProjectCard extends StatelessWidget {
  const ProjectCard({
    required this.summary,
    required this.now,
    required this.onTap,
    required this.onPlay,
    super.key,
  });

  final ProjectSummary summary;
  final DateTime now;
  final VoidCallback onTap;

  /// Nghe bài. Nút chỉ có khi bài đã có âm thanh, kể cả bản cần tạo lại.
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final project = summary.project;
    final radius = BorderRadius.circular(AppRadius.card);
    final duration = minutesSeconds(summary.estimatedDuration);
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
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                _TypeIcon(project.type),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.xxs,
                    children: [
                      Text(
                        project.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(switch (project.type) {
                        ProjectType.passage => l10n.libraryPassageDetail(
                          summary.wordCount,
                          duration,
                        ),
                        ProjectType.dialogue => l10n.libraryDialogueDetail(
                          summary.characterCount,
                          duration,
                        ),
                      }, style: muted),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _StatusBadge(summary.audioStatus),
                          Text(
                            editedLabel(l10n, project.updatedAt, now),
                            style: muted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (summary.audioStatus != AudioStatus.notCreated)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.small),
                      boxShadow: AppElevation.of(context).buttonPrimary,
                    ),
                    child: IconButton.filled(
                      onPressed: onPlay,
                      tooltip: l10n.libraryPlay(project.title),
                      icon: const Icon(Icons.play_arrow),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon(this.type);

  final ProjectType type;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (type) {
      ProjectType.passage => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      ProjectType.dialogue => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: SizedBox.square(
        dimension: AppSize.iconTile,
        child: Icon(type.icon, color: foreground),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.status);

  final AudioStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final (label, background, foreground) = switch (status) {
      AudioStatus.notCreated => (
        l10n.audioStatusNotCreated,
        scheme.surfaceContainerHigh,
        scheme.onSurfaceVariant,
      ),
      AudioStatus.ready => (
        l10n.audioStatusReady,
        colors.audioReady,
        colors.onAudioReady,
      ),
      AudioStatus.needsMix => (
        l10n.audioStatusNeedsMix,
        colors.audioStale,
        colors.onAudioStale,
      ),
      AudioStatus.stale => (
        l10n.audioStatusStale,
        colors.audioStale,
        colors.onAudioStale,
      ),
    };
    return AppPill(
      label: label,
      background: background,
      foreground: foreground,
    );
  }
}
