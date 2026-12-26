import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/tag_text.dart';
import 'tag_editing.dart';

/// Thanh chèn tag phía trên bàn phím, kèm lời giải thích khi con trỏ chạm vào
/// tag sai.
class TagBar extends StatelessWidget {
  const TagBar({
    required this.controller,
    required this.focusNode,
    this.beforeInsert,
    this.afterInsert,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// Gọi quanh lần chèn, để nó là một bước hoàn tác riêng.
  final VoidCallback? beforeInsert;
  final VoidCallback? afterInsert;

  void _insert(BuildContext context, TagKind kind) {
    beforeInsert?.call();
    final isInserted = applyTag(controller, focusNode, kind);
    afterInsert?.call();
    if (!isInserted) {
      showAppToast(context, AppLocalizations.of(context).tagCannotWrap);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => switch (tagProblemAt(value)) {
            null => const SizedBox.shrink(),
            final tag => _Problem(tagProblemMessage(l10n, tag)),
          },
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // Chừa chỗ cho bóng của nút.
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: Row(
            spacing: AppSpacing.xs,
            children: [
              for (final kind in TagKind.values)
                _TagButton(
                  icon: switch (kind) {
                    TagKind.pause => Icons.pause,
                    TagKind.spell => Icons.abc,
                    TagKind.digits => Icons.pin_outlined,
                    TagKind.say => Icons.record_voice_over_outlined,
                  },
                  label: switch (kind) {
                    TagKind.pause => l10n.tagPause,
                    TagKind.spell => l10n.tagSpell,
                    TagKind.digits => l10n.tagDigits,
                    TagKind.say => l10n.tagSay,
                  },
                  tooltip: switch (kind) {
                    TagKind.pause => l10n.tagPauseHint,
                    TagKind.spell => l10n.tagSpellHint(spellExample),
                    TagKind.digits => l10n.tagDigitsHint(digitsExample),
                    TagKind.say => l10n.tagSayHint(sayExample),
                  },
                  color: tagColors(context, kind).$2,
                  onPressed: () => _insert(context, kind),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TagButton extends StatelessWidget {
  const _TagButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: ActionChip(
        avatar: Icon(icon, color: color),
        label: Text(label),
        labelStyle: theme.textTheme.labelMedium!.copyWith(
          color: theme.colorScheme.onSurface,
        ),
        backgroundColor: theme.colorScheme.surface,
        side: BorderSide(color: AppColors.of(context).cardBorder),
        shape: const StadiumBorder(),
        onPressed: onPressed,
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xs,
          children: [
            Icon(Icons.error_outline, size: 16, color: theme.colorScheme.error),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
