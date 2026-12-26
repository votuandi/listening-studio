import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/tts/tts_voices.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import 'voice_preview.dart';

extension VoiceGenderLabel on VoiceGender {
  String label(AppLocalizations l10n) => switch (this) {
    VoiceGender.female => l10n.voicesFemale,
    VoiceGender.male => l10n.voicesMale,
  };
}

extension AccentLabel on Accent {
  String label(AppLocalizations l10n) => switch (this) {
    Accent.uk => l10n.voicesAccentUk,
    Accent.us => l10n.voicesAccentUs,
  };
}

extension VoiceDetail on TtsVoice {
  /// Ví dụ "Nữ · Anh-Anh".
  String detail(AppLocalizations l10n) =>
      l10n.voicesVoiceDetail(gender.label(l10n), accent.label(l10n));
}

/// Thẻ một giọng: chữ cái đầu, tên, giới tính và vùng, nút ★ và nút nghe.
class VoiceTile extends StatelessWidget {
  const VoiceTile({
    required this.voice,
    required this.colorIndex,
    required this.isFavorite,
    required this.playback,
    required this.onFavorite,
    required this.onPlay,
    this.isSelected = false,
    this.onSelect,
    this.takenBy,
    super.key,
  });

  final TtsVoice voice;

  /// Thứ tự của giọng trong gói, để màu không đổi khi lọc.
  final int colorIndex;
  final bool isFavorite;
  final VoicePlayback playback;
  final VoidCallback onFavorite;
  final VoidCallback onPlay;

  /// Giọng đang chọn trong bảng chọn giọng.
  final bool isSelected;

  /// Khác null thì chạm vào tên giọng để chọn.
  final VoidCallback? onSelect;

  /// Người khác trong bài đang dùng giọng này nên không chọn được.
  final String? takenBy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final isIdle = playback == VoicePlayback.idle;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isSelected ? scheme.primaryContainer : scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: !isIdle
            ? Border.all(color: colors.audioPlaying, width: 2)
            : isSelected
            ? Border.all(color: scheme.primary, width: 2)
            : Border.all(color: colors.cardBorder),
        boxShadow: AppElevation.of(context).card,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            Expanded(child: _info(context, l10n)),
            IconButton(
              onPressed: onFavorite,
              isSelected: isFavorite,
              tooltip: l10n.voicesFavorite(voice.name),
              color: scheme.onSurfaceVariant,
              selectedIcon: Icon(Icons.star, color: scheme.secondary),
              icon: const Icon(Icons.star_border),
            ),
            IconButton.filled(
              onPressed: onPlay,
              tooltip: isIdle
                  ? l10n.voicesPlay(voice.name)
                  : l10n.voicesStop(voice.name),
              style: IconButton.styleFrom(
                backgroundColor: !isIdle
                    ? scheme.secondary
                    : isSelected
                    ? scheme.surface
                    : scheme.primaryContainer,
                foregroundColor: isIdle
                    ? scheme.onPrimaryContainer
                    : scheme.onSecondary,
              ),
              icon: VoicePlaybackIcon(playback),
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final detail = theme.textTheme.bodySmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final info = Row(
      spacing: AppSpacing.sm,
      children: [
        _avatar(context),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(voice.name, style: theme.textTheme.titleMedium),
                  ),
                  if (playback == VoicePlayback.playing) ...[
                    const SizedBox(width: AppSpacing.xxs),
                    Icon(
                      Icons.graphic_eq,
                      size: 18,
                      color: AppColors.of(context).audioPlaying,
                    ),
                  ],
                ],
              ),
              Text(voice.detail(l10n), style: detail),
              if (takenBy case final name?)
                Text(l10n.voicePickerTaken(name), style: detail),
            ],
          ),
        ),
      ],
    );
    if (onSelect == null) return MergeSemantics(child: info);
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: isSelected,
        enabled: takenBy == null,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: takenBy == null ? onSelect : null,
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: info,
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (isSelected) {
      return CircleAvatar(
        radius: 20,
        backgroundColor: scheme.primary,
        child: Icon(Icons.check, color: scheme.onPrimary),
      );
    }
    // Màu thứ tư (mực) dành cho nhân vật thứ tư của hội thoại.
    final color = Theme.of(context)
        .extension<CharacterColors>()!
        .colors[colorIndex % 3];
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 20,
        backgroundColor: color.background,
        child: Text(
          voice.name[0],
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.titleLarge!
              .copyWith(color: color.foreground),
        ),
      ),
    );
  }
}

/// Hình trên nút nghe thử, đổi theo tình trạng của giọng.
class VoicePlaybackIcon extends StatelessWidget {
  const VoicePlaybackIcon(this.playback, {super.key});

  final VoicePlayback playback;

  @override
  Widget build(BuildContext context) => switch (playback) {
    VoicePlayback.idle => const Icon(Icons.play_arrow),
    VoicePlayback.playing => const Icon(Icons.stop),
    VoicePlayback.preparing => SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: Theme.of(context).colorScheme.onSecondary,
      ),
    ),
  };
}

/// Nút nghe thử đứng cạnh một lượt thoại hoặc một câu của bài.
class TextPreviewButton extends StatelessWidget {
  const TextPreviewButton({
    required this.playback,
    required this.playLabel,
    required this.stopLabel,
    required this.onPressed,
    super.key,
  });

  final VoicePlayback playback;
  final String playLabel;

  /// Nhãn khi đang tạo hoặc đang phát.
  final String stopLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isIdle = playback == VoicePlayback.idle;
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: isIdle ? playLabel : stopLabel,
      style: IconButton.styleFrom(
        backgroundColor: isIdle ? scheme.primaryContainer : scheme.secondary,
        foregroundColor: isIdle
            ? scheme.onPrimaryContainer
            : scheme.onSecondary,
      ),
      icon: VoicePlaybackIcon(playback),
    );
  }
}
