import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/character.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/character_avatar.dart';
import '../dictionary/fix_reading.dart';
import 'tag_bar.dart';

/// Thanh soạn ở đáy màn hội thoại: người nói, ô nhập và nút xác nhận. Dùng cho
/// cả lượt mới lẫn lượt đang sửa.
class DialogueComposer extends StatelessWidget {
  const DialogueComposer({
    required this.label,
    required this.characters,
    required this.speaker,
    required this.onSpeakerChanged,
    required this.controller,
    required this.focusNode,
    required this.submitIcon,
    required this.submitLabel,
    required this.onSubmit,
    required this.onFixReading,
    this.emptyError,
    this.autofocus = false,
    super.key,
  });

  /// Chữ đứng trước nút chọn người nói.
  final String label;
  final List<Character> characters;
  final Character speaker;
  final ValueChanged<Character> onSpeakerChanged;
  final TextEditingController controller;
  final FocusNode focusNode;
  final IconData submitIcon;
  final String submitLabel;

  /// Chỉ được gọi khi ô nhập có chữ.
  final VoidCallback onSubmit;

  /// Sửa cách đọc của từ đang chọn.
  final ValueChanged<String> onFixReading;

  /// Lỗi hiện dưới ô nhập khi trống; null thì để trống là bình thường.
  final String? emptyError;
  final bool autofocus;

  void _submit() {
    if (controller.text.trim().isNotEmpty) onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Scaffold không đẩy thanh đáy lên trên bàn phím.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(AppSpacing.sm),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border.all(color: AppColors.of(context).cardBorder),
            borderRadius: BorderRadius.circular(AppRadius.navBar),
            boxShadow: AppElevation.of(context).card,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xxs,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    _SpeakerButton(
                      characters: characters,
                      speaker: speaker,
                      onChanged: onSpeakerChanged,
                    ),
                  ],
                ),
                ValueListenableBuilder(
                  valueListenable: controller,
                  builder: (context, value, _) =>
                      _input(context, isEmpty: value.text.trim().isEmpty),
                ),
                // Chỉ hiện khi đang gõ, để màn nhỏ còn chỗ cho các lượt thoại.
                ListenableBuilder(
                  listenable: focusNode,
                  builder: (_, _) => focusNode.hasFocus
                      ? TagBar(controller: controller, focusNode: focusNode)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(BuildContext context, {required bool isEmpty}) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        Expanded(
          // Enter của bàn phím ngoài là xác nhận, không xuống dòng.
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter): _submit,
              const SingleActivator(LogicalKeyboardKey.numpadEnter): _submit,
            },
            child: Semantics(
              label: l10n.dialogueLineLabel,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: autofocus,
                minLines: 1,
                maxLines: 4,
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                contextMenuBuilder: (_, editable) =>
                    readingContextMenu(editable, onFixReading: onFixReading),
                // Có hàm này thì Flutter không tự đóng bàn phím.
                onEditingComplete: _submit,
                decoration: InputDecoration(
                  hintText: l10n.dialogueLineHint,
                  errorText: isEmpty ? emptyError : null,
                ),
              ),
            ),
          ),
        ),
        _SubmitButton(
          icon: submitIcon,
          label: submitLabel,
          onPressed: isEmpty ? null : _submit,
        ),
      ],
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final elevation = AppElevation.of(context);
    final radius = BorderRadius.circular(AppRadius.button);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: onPressed == null
            ? elevation.buttonDisabled
            : elevation.buttonPrimary,
      ),
      child: IconButton.filled(
        onPressed: onPressed,
        tooltip: label,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppSize.button),
          shape: RoundedRectangleBorder(borderRadius: radius),
          disabledBackgroundColor: AppColors.of(context).disabled,
          disabledForegroundColor: AppColors.of(context).onDisabled,
        ),
        icon: Icon(icon),
      ),
    );
  }
}

/// Nút hiện người đang được chọn, chạm để đổi. Không giành focus của ô nhập
/// nên bàn phím vẫn mở.
class _SpeakerButton extends StatelessWidget {
  const _SpeakerButton({
    required this.characters,
    required this.speaker,
    required this.onChanged,
  });

  final List<Character> characters;
  final Character speaker;
  final ValueChanged<Character> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuAnchor(
      menuChildren: [
        for (final character in characters)
          MenuItemButton(
            leadingIcon: _avatar(character),
            trailingIcon: character.id == speaker.id
                ? const Icon(Icons.check)
                : null,
            onPressed: () => onChanged(character),
            child: Text(character.name),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        hint: AppLocalizations.of(context).dialogueSpeaker,
        child: TextButton(
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.all(AppSpacing.xxs),
            foregroundColor: theme.colorScheme.onSurface,
            textStyle: theme.textTheme.labelMedium,
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [
              _avatar(speaker),
              Flexible(child: Text(speaker.name)),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(Character character) =>
      CharacterAvatar(name: character.name, colorIndex: character.colorIndex);
}
