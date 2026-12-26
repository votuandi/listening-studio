import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../data/providers.dart';
import '../../data/repositories/character_repository.dart';
import '../../domain/character.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/character_avatar.dart';
import '../../ui/confirm_dialog.dart';
import 'character_dialogs.dart';

/// Dải chip nhân vật: thêm, chạm hoặc bấm giữ một chip để đổi tên hay xoá.
class CharacterStrip extends ConsumerWidget {
  const CharacterStrip({
    required this.projectId,
    required this.characters,
    super.key,
  });

  final int projectId;
  final List<Character> characters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          // Đứng đầu như mockup để luôn thấy được khi tên dài.
          if (characters.length < maxCharacters)
            ActionChip(
              avatar: Icon(Icons.add, color: scheme.primary),
              label: Text(l10n.characterAdd),
              tooltip: l10n.characterAddTooltip,
              shape: const StadiumBorder(),
              side: BorderSide(color: scheme.primary, width: 2),
              backgroundColor: scheme.surface,
              labelStyle: Theme.of(context).textTheme.labelMedium!
                  .copyWith(color: scheme.primary),
              onPressed: () => _save(
                context,
                ref,
                (repository) => repository.create(projectId: projectId),
              ),
            ),
          for (final character in characters)
            GestureDetector(
              onLongPress: () => _openActions(context, ref, character),
              child: ActionChip(
                avatar: CharacterAvatar(
                  name: character.name,
                  colorIndex: character.colorIndex,
                ),
                label: Text(character.name),
                shape: const StadiumBorder(),
                side: BorderSide(color: scheme.outlineVariant, width: 1.5),
                backgroundColor: scheme.surface,
                labelStyle: Theme.of(context).textTheme.labelMedium!
                    .copyWith(color: scheme.onSurface),
                onPressed: () => _openActions(context, ref, character),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openActions(
    BuildContext context,
    WidgetRef ref,
    Character character,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final action = await showCharacterSheet(
      context,
      character,
      canDelete: characters.length > minCharacters,
    );
    if (action == null || !context.mounted) return;
    return switch (action) {
      CharacterAction.rename => _rename(context, ref, character),
      CharacterAction.delete => _delete(context, ref, character),
    };
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    Character character,
  ) async {
    final name = await showRenameCharacterDialog(
      context,
      name: character.name,
      others: [
        for (final other in characters)
          if (other.id != character.id) other.name,
      ],
    );
    if (name == null || name == character.name || !context.mounted) return;
    await _save(
      context,
      ref,
      (repository) => repository.rename(character.id, name),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Character character,
  ) async {
    final l10n = AppLocalizations.of(context);
    final int turnCount;
    try {
      // Đếm lúc hỏi, không lấy số đang vẽ trên màn.
      turnCount = await ref
          .read(characterRepositoryProvider)
          .countTurns(character.id);
    } on Exception {
      if (context.mounted) showAppToast(context, l10n.characterNotSaved);
      return;
    }
    if (!context.mounted) return;
    if (turnCount == 0) {
      final confirmed = await showConfirmDialog(
        context,
        title: l10n.characterDeleteTitle(character.name),
        message: l10n.characterDeleteNoTurns(character.name),
        confirmLabel: l10n.characterDelete,
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
      return _save(
        context,
        ref,
        (repository) => repository.delete(character.id),
      );
    }
    final choice = await showDeleteCharacterDialog(
      context,
      character: character,
      others: [
        for (final other in characters)
          if (other.id != character.id) other,
      ],
      turnCount: turnCount,
    );
    if (choice == null || !context.mounted) return;
    await _save(
      context,
      ref,
      (repository) => repository.delete(
        character.id,
        moveTurnsTo: choice.moveTo,
        deleteTurns: choice.moveTo == null,
      ),
    );
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(CharacterRepository repository) change,
  ) async {
    try {
      await change(ref.read(characterRepositoryProvider));
    } on CharacterException catch (error) {
      // Bấm + liền tay khi vừa đủ nhân vật: nút sắp ẩn, không cần báo.
      if (error.problem == CharacterProblem.tooMany) return;
      if (context.mounted) _showNotSaved(context);
    } on Exception {
      if (context.mounted) _showNotSaved(context);
    }
  }

  void _showNotSaved(BuildContext context) =>
      showAppToast(context, AppLocalizations.of(context).characterNotSaved);
}
