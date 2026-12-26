import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';
import '../app/theme/app_theme_extensions.dart';
import '../l10n/generated/app_localizations.dart';
import 'character_avatar.dart';
import 'stale_mark.dart';
import 'tag_text.dart';

/// Một lượt thoại dạng bong bóng chat, căn trái hoặc phải.
class DialogueBubble extends StatelessWidget {
  const DialogueBubble({
    required this.characterName,
    required this.colorIndex,
    required this.number,
    required this.text,
    required this.duration,
    this.alignRight = false,
    this.selected = false,
    this.isStale = false,
    this.isPlaying = false,
    this.onTap,
    super.key,
  });

  final String characterName;
  final int colorIndex;

  /// Số thứ tự của lượt, từ 1.
  final int number;
  final String text;

  /// Thời lượng ước tính, ví dụ "~0:04".
  final String duration;
  final bool alignRight;

  /// Đang được sửa.
  final bool selected;

  /// Giọng đã đổi, cần tạo lại âm thanh.
  final bool isStale;

  /// Đang phát lượt này.
  final bool isPlaying;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final detail = theme.textTheme.bodySmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    const corner = Radius.circular(AppRadius.card);
    const tail = Radius.circular(6);
    final avatar = CharacterAvatar(name: characterName, colorIndex: colorIndex);
    final radius = BorderRadius.only(
      topLeft: corner,
      topRight: corner,
      bottomLeft: alignRight ? corner : tail,
      bottomRight: alignRight ? tail : corner,
    );
    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xxs,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              Text(
                characterName,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: CharacterColors.of(context).colors[colorIndex].text,
                ),
              ),
              Text(l10n.dialogueTurnNumber(number), style: detail),
              Text(duration, style: detail),
              if (isStale) StaleMark(l10n.audioStatusStale),
            ],
          ),
          Text.rich(
            tagTextSpan(context, text),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
    final bubble = DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: isPlaying
            ? Border.all(color: AppColors.of(context).audioPlaying, width: 2.5)
            : selected
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : Border.all(color: AppColors.of(context).cardBorder),
        borderRadius: radius,
        boxShadow: AppElevation.of(context).card,
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: content,
              ),
            ),
    );
    return MergeSemantics(
      child: Row(
        // Vừa bằng bong bóng để đặt được nút nghe sát cạnh.
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: alignRight
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: AppSpacing.xs,
        children: [
          if (!alignRight) avatar,
          Flexible(child: bubble),
          if (alignRight) avatar,
        ],
      ),
    );
  }
}
