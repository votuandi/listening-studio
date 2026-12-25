import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';

/// Hai lượt thoại và một dải sóng âm (mockup O01).
class DialogueIllustration extends StatelessWidget {
  const DialogueIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Canvas(
      children: [
        Positioned(
          left: 28,
          top: 56,
          child: _TiltedCard(
            width: 220,
            degrees: -4,
            leading: const _Avatar(index: 0),
            label: l10n.onboardingSampleLineA,
          ),
        ),
        Positioned(
          right: 20,
          top: 140,
          child: _TiltedCard(
            width: 210,
            degrees: 3,
            leading: const _Avatar(index: 1),
            label: l10n.onboardingSampleLineB,
          ),
        ),
        const Positioned(left: 46, bottom: 44, child: _Waveform()),
      ],
    );
  }
}

/// Các tuỳ chỉnh theo đề thi và file xuất ra.
class ExamIllustration extends StatelessWidget {
  const ExamIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return _Canvas(
      children: [
        Positioned(
          left: 34,
          top: 52,
          child: _TiltedCard(
            width: 180,
            degrees: -4,
            leading: _IconTile(
              icon: Icons.repeat,
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
            ),
            label: l10n.onboardingSampleRepeat,
          ),
        ),
        Positioned(
          right: 22,
          top: 132,
          child: _TiltedCard(
            width: 210,
            degrees: 3,
            leading: _IconTile(
              icon: Icons.timer_outlined,
              background: scheme.secondaryContainer,
              foreground: scheme.onSecondaryContainer,
            ),
            label: l10n.onboardingSamplePause,
          ),
        ),
        Positioned(
          left: 52,
          top: 220,
          child: _TiltedCard(
            width: 214,
            degrees: -2,
            leading: _IconTile(
              icon: Icons.audio_file_outlined,
              background: scheme.tertiaryContainer,
              foreground: scheme.onTertiaryContainer,
            ),
            label: l10n.onboardingSampleExport,
          ),
        ),
      ],
    );
  }
}

/// Khung 330×330 với vòng tròn nền như trong mockup.
class _Canvas extends StatelessWidget {
  const _Canvas({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 330,
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.2, -0.3),
                    radius: 0.7,
                    colors: [scheme.surface, scheme.primaryContainer],
                  ),
                ),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _TiltedCard extends StatelessWidget {
  const _TiltedCard({
    required this.width,
    required this.degrees,
    required this.leading,
    required this.label,
  });

  final double width;
  final double degrees;
  final Widget leading;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Transform.rotate(
      angle: degrees * math.pi / 180,
      child: Container(
        width: width,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.of(context).cardBorder),
          boxShadow: AppElevation.of(context).card,
        ),
        child: Row(
          spacing: 10,
          children: [
            leading,
            Expanded(child: Text(label, style: theme.textTheme.labelMedium)),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context)
        .extension<CharacterColors>()!
        .colors[index];
    return CircleAvatar(
      radius: 18,
      backgroundColor: colors.background,
      child: Text(
        String.fromCharCode('A'.codeUnitAt(0) + index),
        style: Theme.of(context).textTheme.titleMedium!
            .copyWith(color: colors.foreground),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: SizedBox.square(
        dimension: 36,
        child: Icon(icon, size: 20, color: foreground),
      ),
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform();

  static const _heights = [18, 34, 52, 28, 44, 60, 36, 22, 46, 30, 16];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = [scheme.tertiary, scheme.primary, scheme.secondary];
    return Container(
      width: 238,
      height: 84,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppElevation.of(context).card,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 5,
        children: [
          Icon(Icons.headphones_outlined, color: scheme.primary),
          for (final (i, height) in _heights.indexed)
            DecoratedBox(
              decoration: ShapeDecoration(
                color: palette[i % palette.length],
                shape: const StadiumBorder(),
              ),
              child: SizedBox(width: 8, height: height.toDouble()),
            ),
        ],
      ),
    );
  }
}
