import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/character.dart';
import '../../domain/dialogue_import.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/warning_box.dart';

/// Nhiều hơn mức này thì gần như chắc chắn cột A không phải tên nhân vật.
const _maxShownNames = 30;

/// Các tên tìm thấy trong file, chọn để gộp thành một nhân vật hoặc bỏ.
class ImportNameList extends StatefulWidget {
  const ImportNameList({
    required this.plan,
    required this.onMerge,
    required this.onRemove,
    required this.onReset,
    super.key,
  });

  final ImportPlan plan;

  /// Gộp các tên [keys] vào tên [target], là một trong số đó.
  final void Function(Set<String> keys, String target) onMerge;
  final ValueChanged<Set<String>> onRemove;

  /// Null khi chưa gộp hay bỏ tên nào.
  final VoidCallback? onReset;

  @override
  State<ImportNameList> createState() => _ImportNameListState();
}

class _ImportNameListState extends State<ImportNameList> {
  final _selected = <String>{};

  void _apply(void Function(Set<String> keys) action) {
    final keys = {..._selected};
    _selected.clear();
    action(keys);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final ImportPlan(:characters) = widget.plan;
    final chosen = [
      for (final character in characters)
        if (_selected.contains(character.key)) character,
    ];
    final inProject = chosen.where((c) => c.inProject);
    // Giữ tên đang có trong bài, rồi tới tên đầu tiên dùng được.
    final target =
        inProject.firstOrNull ??
        chosen.where((c) => !c.isTooLong).firstOrNull ??
        chosen.firstOrNull;
    final hidden = characters.length - _maxShownNames;
    return ImportCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xxs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.importNamesTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (widget.plan.hasTooManyCharacters)
                WarningBox(
                  l10n.importNamesTooMany(maxCharacters, characters.length),
                ),
              if (widget.plan.hasTooLongName)
                WarningBox(l10n.importNamesTooLong(maxCharacterNameLength)),
              Text(l10n.importNamesHint, style: muted),
            ],
          ),
        ),
        for (final character in characters.take(_maxShownNames))
          CheckboxListTile(
            value: _selected.contains(character.key),
            onChanged: (_) => setState(() {
              if (!_selected.remove(character.key)) {
                _selected.add(character.key);
              }
            }),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(character.name, style: theme.textTheme.bodyLarge),
            subtitle: Text(
              character.inProject
                  ? l10n.importNamesInProject(character.turnCount)
                  : l10n.importNamesTurns(character.turnCount),
              style: muted,
            ),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text(l10n.importNamesMore(hidden), style: muted),
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              AppButton(
                label: l10n.importNamesMerge,
                variant: AppButtonVariant.soft,
                size: AppButtonSize.medium,
                onPressed: chosen.length > 1 && inProject.length < 2
                    ? () => _apply((keys) => widget.onMerge(keys, target!.key))
                    : null,
              ),
              AppButton(
                label: l10n.importNamesRemove,
                variant: AppButtonVariant.outline,
                size: AppButtonSize.medium,
                onPressed: chosen.isNotEmpty && inProject.isEmpty
                    ? () => _apply(widget.onRemove)
                    : null,
              ),
              if (widget.onReset case final reset?)
                AppButton(
                  label: l10n.importNamesReset,
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.medium,
                  onPressed: () => _apply((_) => reset()),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Khung trắng nổi khối của màn xem trước.
class ImportCard extends StatelessWidget {
  const ImportCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.card),
      boxShadow: AppElevation.of(context).card,
    ),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.of(context).cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}
