import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../l10n/generated/app_localizations.dart';
import 'voice_pack_labels.dart';

/// Tình trạng gói giọng ở đầu Thư viện: banner vàng khi chưa có, chip khi đang
/// chờ hoặc đang tải, ẩn khi đã có giọng.
class VoicePackBanner extends ConsumerWidget {
  const VoicePackBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void openPacks() => context.push(AppRoutes.voicePacks);
    return switch (ref.watch(voicePackStatusProvider)) {
      VoicePackReady() => const SizedBox.shrink(),
      VoicePackMissing() => _MissingBanner(onTap: openPacks),
      VoicePackQueued(:final pack, :final wifiOnly) => _StatusChip(
        icon: Icon(wifiOnly ? Icons.wifi : Icons.schedule),
        label: wifiOnly
            ? l10n.voicePackQueuedWifi(pack.name(l10n))
            : l10n.voicePackQueued(pack.name(l10n)),
        onTap: openPacks,
      ),
      VoicePackDownloading(:final progress) => _StatusChip(
        icon: CircularProgressIndicator(value: progress, strokeWidth: 3),
        label: l10n.voicePackDownloading((progress * 100).floor()),
      ),
    };
  }
}

class _MissingBanner extends StatelessWidget {
  const _MissingBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final style = Theme.of(context).textTheme.titleMedium!
        .copyWith(color: colors.onWarning);
    return Semantics(
      button: true,
      child: Material(
        color: colors.warning,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(color: colors.warningBorder, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(Icons.warning_amber_outlined, color: colors.onWarning),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: AppSpacing.sm,
                    children: [
                      Text(l10n.voicePackMissing, style: style),
                      Text(
                        l10n.voicePackMissingAction,
                        style: style.copyWith(
                          decoration: TextDecoration.underline,
                          decorationColor: colors.onWarning,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.icon, required this.label, this.onTap});

  final Widget icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.navBar),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSize.buttonMedium,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.xs,
                  children: [
                    IconTheme.merge(
                      data: IconThemeData(color: color, size: 20),
                      child: SizedBox.square(dimension: 20, child: icon),
                    ),
                    Flexible(
                      child: Text(
                        label,
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
