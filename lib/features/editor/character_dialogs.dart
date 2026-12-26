import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../domain/character.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text_field.dart';
import '../../ui/confirm_dialog.dart';

enum CharacterAction { rename, delete }

/// Hỏi muốn làm gì với [character]; null khi đóng bảng.
Future<CharacterAction?> showCharacterSheet(
  BuildContext context,
  Character character, {
  required bool canDelete,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<CharacterAction>(
    context,
    title: character.name,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      void choose(CharacterAction action) => Navigator.of(context).pop(action);
      return Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.edit_outlined),
            title: Text(l10n.characterRename),
            onTap: () => choose(CharacterAction.rename),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            enabled: canDelete,
            iconColor: scheme.error,
            textColor: scheme.error,
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.characterDelete),
            subtitle: canDelete
                ? null
                : Text(l10n.characterDeleteMinimum(minCharacters)),
            onTap: () => choose(CharacterAction.delete),
          ),
        ],
      );
    },
  );
}

/// Hỏi tên mới, chỉ cho lưu tên hợp lệ. Trả về null khi huỷ.
Future<String?> showRenameCharacterDialog(
  BuildContext context, {
  required String name,
  required List<String> others,
}) => showDialog<String>(
  context: context,
  builder: (_) => _RenameDialog(name: name, others: others),
);

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name, required this.others});

  final String name;
  final List<String> others;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(
    text: widget.name,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);

  CharacterProblem? get _problem =>
      checkCharacterName(_name.text, widget.others);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (_problem == null) Navigator.of(context).pop(_name.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final problem = _problem;
    return AppDialog(
      title: l10n.characterRenameTitle,
      body: AppTextField(
        label: l10n.characterNameLabel,
        controller: _name,
        autofocus: true,
        helper: l10n.characterNameLength(
          cleanCharacterName(_name.text).characters.length,
          maxCharacterNameLength,
        ),
        error: switch (problem) {
          CharacterProblem.emptyName => l10n.characterNameEmpty,
          CharacterProblem.nameTooLong => l10n.characterNameTooLong(
            maxCharacterNameLength,
          ),
          CharacterProblem.duplicateName => l10n.characterNameDuplicate,
          _ => null,
        },
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
      ),
      actions: _DialogActions(
        confirm: AppButton(
          label: l10n.actionSave,
          size: AppButtonSize.medium,
          onPressed: problem == null ? _submit : null,
        ),
      ),
    );
  }
}

/// Cách xử lý lượt thoại của nhân vật bị xoá. [moveTo] null là xoá luôn.
typedef TurnsChoice = ({int? moveTo});

/// Hỏi chuyển [turnCount] lượt thoại của [character] cho ai trong [others] hay
/// xoá luôn. Trả về null khi huỷ.
Future<TurnsChoice?> showDeleteCharacterDialog(
  BuildContext context, {
  required Character character,
  required List<Character> others,
  required int turnCount,
}) => showDialog<TurnsChoice>(
  context: context,
  builder: (_) =>
      _DeleteDialog(character: character, others: others, turnCount: turnCount),
);

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({
    required this.character,
    required this.others,
    required this.turnCount,
  });

  final Character character;
  final List<Character> others;
  final int turnCount;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  late TurnsChoice _choice = (moveTo: widget.others.first.id);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppDialog(
      title: l10n.characterDeleteTitle(widget.character.name),
      message: l10n.characterDeleteTurns(
        widget.character.name,
        widget.turnCount,
      ),
      body: RadioGroup<TurnsChoice>(
        groupValue: _choice,
        onChanged: (choice) => setState(() => _choice = choice!),
        child: Column(
          spacing: AppSpacing.xs,
          children: [
            for (final other in widget.others)
              _option((moveTo: other.id), other.name),
            _option((
              moveTo: null,
            ), l10n.characterDeleteTurnsToo(widget.turnCount)),
          ],
        ),
      ),
      actions: _DialogActions(
        confirm: AppButton(
          label: l10n.characterDelete,
          variant: AppButtonVariant.danger,
          size: AppButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(_choice),
        ),
      ),
    );
  }

  Widget _option(TurnsChoice choice, String label) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = choice == _choice;
    return RadioListTile<TurnsChoice>(
      value: choice,
      title: Text(label, style: theme.textTheme.labelLarge),
      contentPadding: const EdgeInsets.only(right: AppSpacing.sm),
      tileColor: selected ? scheme.primaryContainer : scheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
    );
  }
}

class _DialogActions extends StatelessWidget {
  const _DialogActions({required this.confirm});

  final Widget confirm;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.sm,
    children: [
      Expanded(
        child: AppButton(
          label: AppLocalizations.of(context).actionCancel,
          variant: AppButtonVariant.outline,
          size: AppButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      Expanded(child: confirm),
    ],
  );
}
