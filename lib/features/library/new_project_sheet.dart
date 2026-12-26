import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_sheet.dart';
import 'library_labels.dart';
import 'project_card.dart';

/// Loại bài muốn tạo; [fromFile] là lấy nội dung từ file.
typedef NewProjectChoice = ({ProjectType type, bool fromFile});

/// Hỏi loại bài nghe muốn tạo; null khi đóng bảng.
Future<NewProjectChoice?> showNewProjectSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<NewProjectChoice>(
    context,
    title: l10n.newProjectTitle,
    subtitle: l10n.newProjectSubtitle,
    builder: (context) => Column(
      spacing: AppSpacing.md,
      children: [
        for (final (type, description) in [
          (ProjectType.passage, l10n.newProjectPassageDescription),
          (ProjectType.dialogue, l10n.newProjectDialogueDescription),
        ])
          _TypeOption(
            type: type,
            description: description,
            onTap: () =>
                Navigator.of(context).pop((type: type, fromFile: false)),
          ),
        Row(
          spacing: AppSpacing.sm,
          children: [
            const Expanded(child: Divider()),
            Expanded(
              flex: 2,
              child: Text(
                l10n.newProjectFromFile,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        Row(
          spacing: AppSpacing.sm,
          children: [
            for (final (type, label, icon) in [
              (
                ProjectType.passage,
                l10n.newProjectPassageFile,
                Icons.description_outlined,
              ),
              (
                ProjectType.dialogue,
                l10n.newProjectDialogueFile,
                Icons.table_chart_outlined,
              ),
            ])
              Expanded(
                child: AppButton(
                  label: label,
                  icon: icon,
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  onPressed: () =>
                      Navigator.of(context).pop((type: type, fromFile: true)),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.type,
    required this.description,
    required this.onTap,
  });

  final ProjectType type;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = switch (type) {
      ProjectType.passage => (scheme.secondary, scheme.onSecondary),
      ProjectType.dialogue => (scheme.primary, scheme.onPrimary),
    };
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: scheme.outlineVariant, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: Icon(type.icon, size: 28, color: foreground),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label(AppLocalizations.of(context)),
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
