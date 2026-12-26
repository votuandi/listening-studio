import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/character.dart';
import '../../domain/project.dart';
import '../../domain/segment.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/dialogue_bubble.dart';
import '../../ui/empty_state.dart';
import 'character_strip.dart';
import 'dialogue_controller.dart';
import 'title_field.dart';

/// Màn soạn hội thoại: tiêu đề, dải nhân vật và các lượt thoại. Lượt thoại mới
/// chỉ đọc; US-18 thêm thanh soạn, sửa, kéo thả và vuốt xoá.
class DialogueEditor extends ConsumerWidget {
  const DialogueEditor(this.project, {this.isNew = false, super.key});

  final Project project;
  final bool isNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final characters = ref.watch(projectCharactersProvider(project.id));
    final turns = ref.watch(projectTurnsProvider(project.id));
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppBackgrounds.of(context).purple),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(l10n.editorDialogueTitle),
        ),
        body: SafeArea(
          top: false,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.xxs,
                  AppSpacing.screen,
                  AppSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(
                  child: TitleField(project, isNew: isNew, autofocus: isNew),
                ),
              ),
              if (characters.hasError || turns.hasError)
                SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.error_outline,
                    title: l10n.editorErrorTitle,
                    message: l10n.libraryErrorMessage,
                    action: AppButton(
                      label: l10n.actionRetry,
                      onPressed: () {
                        ref
                          ..invalidate(projectCharactersProvider(project.id))
                          ..invalidate(projectTurnsProvider(project.id));
                      },
                    ),
                  ),
                )
              else if ((characters.value, turns.value) case (
                final characters?,
                final turns?,
              )) ...[
                SliverToBoxAdapter(
                  child: CharacterStrip(
                    projectId: project.id,
                    characters: characters,
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.md,
                    AppSpacing.screen,
                    AppSpacing.xxl,
                  ),
                  sliver: turns.isEmpty
                      ? const SliverToBoxAdapter(child: _NoTurns())
                      : _Turns(characters: characters, turns: turns),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NoTurns extends StatelessWidget {
  const _NoTurns();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppLocalizations.of(context).editorContentUnavailable,
      style: theme.textTheme.bodyMedium!.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _Turns extends StatelessWidget {
  const _Turns({required this.characters, required this.turns});

  final List<Character> characters;
  final List<Segment> turns;

  @override
  Widget build(BuildContext context) => SliverList.separated(
    itemCount: turns.length,
    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
    itemBuilder: (_, i) {
      final position = characters.indexWhere(
        (c) => c.id == turns[i].characterId,
      );
      // Vừa xoá nhân vật: danh sách nhân vật tới trước danh sách lượt thoại.
      if (position < 0) return const SizedBox.shrink();
      return DialogueBubble(
        characterName: characters[position].name,
        colorIndex: characters[position].colorIndex,
        number: i + 1,
        text: turns[i].content,
        alignRight: position.isOdd,
      );
    },
  );
}
