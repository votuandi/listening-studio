import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/tts/tts_voices.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';

extension VoiceGenderLabel on VoiceGender {
  String label(AppLocalizations l10n) => switch (this) {
    VoiceGender.female => l10n.voicesFemale,
    VoiceGender.male => l10n.voicesMale,
  };
}

enum VoicePlayback { idle, preparing, playing }

/// Thẻ một giọng: chữ cái đầu, tên, giới tính và vùng, nút ★ và nút nghe.
class VoiceTile extends StatelessWidget {
  const VoiceTile({
    required this.voice,
    required this.colorIndex,
    required this.isFavorite,
    required this.playback,
    required this.onFavorite,
    required this.onPlay,
    super.key,
  });

  final TtsVoice voice;

  /// Thứ tự của giọng trong gói, để màu không đổi khi lọc.
  final int colorIndex;
  final bool isFavorite;
  final VoicePlayback playback;
  final VoidCallback onFavorite;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final isIdle = playback == VoicePlayback.idle;
    final accent = switch (voice.accent) {
      Accent.uk => l10n.voicesAccentUk,
      Accent.us => l10n.voicesAccentUs,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: isIdle
            ? Border.all(color: colors.cardBorder)
            : Border.all(color: colors.audioPlaying, width: 2),
        boxShadow: AppElevation.of(context).card,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            _avatar(context),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            voice.name,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (playback == VoicePlayback.playing) ...[
                          const SizedBox(width: AppSpacing.xxs),
                          Icon(
                            Icons.graphic_eq,
                            size: 18,
                            color: colors.audioPlaying,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      l10n.voicesVoiceDetail(voice.gender.label(l10n), accent),
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
                backgroundColor: isIdle
                    ? scheme.primaryContainer
                    : scheme.secondary,
                foregroundColor: isIdle
                    ? scheme.onPrimaryContainer
                    : scheme.onSecondary,
              ),
              icon: switch (playback) {
                VoicePlayback.idle => const Icon(Icons.play_arrow),
                VoicePlayback.playing => const Icon(Icons.stop),
                VoicePlayback.preparing => SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.onSecondary,
                  ),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatar(BuildContext context) {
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
