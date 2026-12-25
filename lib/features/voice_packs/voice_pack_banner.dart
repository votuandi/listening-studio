import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../domain/voice_pack.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import 'voice_pack_labels.dart';

/// Tình trạng gói giọng ở đầu Thư viện: banner vàng khi chưa có, chip khi đang
/// chờ, thẻ tiến trình khi đang tải, ẩn khi đã có giọng.
class VoicePackBanner extends ConsumerWidget {
  const VoicePackBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final downloads = ref.watch(voicePackDownloadsProvider);
    void openPacks() => context.push(AppRoutes.voicePacks);
    return switch (ref.watch(voicePackStatusProvider)) {
      VoicePackReady() => const SizedBox.shrink(),
      VoicePackMissing() => _MissingBanner(onTap: openPacks),
      VoicePackQueued(:final pack, :final wait) => _StatusChip(
        icon: switch (wait) {
          DownloadWait.wifi => Icons.wifi,
          DownloadWait.network => Icons.wifi_off,
          null => Icons.schedule,
        },
        label: switch (wait) {
          DownloadWait.wifi => l10n.voicePackQueuedWifi(pack.name(l10n)),
          DownloadWait.network => l10n.voicePackQueuedNetwork(pack.name(l10n)),
          null => l10n.voicePackQueued(pack.name(l10n)),
        },
        onTap: openPacks,
      ),
      VoicePackDownloading(
        :final pack,
        :final progress,
        :final totalBytes,
        :final timeRemaining,
      ) =>
        _ProgressCard(
          icon: Icons.download_outlined,
          title: l10n.voicePackDownloading((progress * 100).floor()),
          details: [
            _size(l10n, pack, progress, totalBytes),
            if (timeRemaining != null)
              timeRemaining.inSeconds < 60
                  ? l10n.voicePackLessThanMinuteLeft
                  : l10n.voicePackMinutesLeft(
                      (timeRemaining.inSeconds / 60).round(),
                    ),
          ],
          progress: progress,
          action: IconButton.filledTonal(
            onPressed: downloads.pause,
            tooltip: l10n.voicePackPause,
            icon: const Icon(Icons.pause),
          ),
        ),
      VoicePackPaused(
        :final pack,
        :final progress,
        :final wait,
        :final totalBytes,
      ) =>
        _ProgressCard(
          icon: wait == null ? Icons.pause : Icons.wifi_off,
          title: wait == null
              ? l10n.voicePackPaused
              : l10n.voicePackPausedNetwork,
          details: [
            _size(l10n, pack, progress, totalBytes),
            if (wait == DownloadWait.wifi) l10n.voicePackNeedsWifi,
          ],
          progress: progress,
          // Mở màn chọn gói để đổi gói hoặc đồng ý dùng dữ liệu di động.
          onTap: openPacks,
          action: wait == null
              ? IconButton.filledTonal(
                  onPressed: downloads.resume,
                  tooltip: l10n.voicePackResume,
                  icon: const Icon(Icons.play_arrow),
                )
              : null,
        ),
      VoicePackInstalling(:final pack) => _ProgressCard(
        icon: Icons.inventory_2_outlined,
        title: l10n.voicePackInstalling,
        details: [l10n.voicePackDownloadName(pack.name(l10n))],
      ),
      VoicePackFailed(:final pack, :final error, :final missingMb) =>
        _ErrorCard(
          message: switch (error) {
            VoicePackError.corrupted => l10n.voicePackCorrupted,
            VoicePackError.notEnoughSpace => l10n.voicePackNotEnoughSpace(
              missingMb ?? 0,
              pack.name(l10n),
            ),
            VoicePackError.connection => l10n.voicePackConnectionFailed,
            VoicePackError.notConfigured => l10n.voicePackNotConfigured,
            VoicePackError.installFailed => l10n.voicePackInstallFailed,
          },
          onRetry: downloads.retry,
          onTap: openPacks,
        ),
    };
  }

  static String _size(
    AppLocalizations l10n,
    VoicePack pack,
    double progress,
    int? totalBytes,
  ) {
    if (totalBytes == null) return l10n.voicePackDownloadName(pack.name(l10n));
    return l10n.voicePackDownloadedSize(
      pack.name(l10n),
      (progress * totalBytes / bytesPerMb).floor(),
      (totalBytes / bytesPerMb).ceil(),
    );
  }
}

/// Khung chung của thẻ tiến trình và thẻ lỗi.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppElevation.of(context).card,
      ),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: AppColors.of(context).cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CardIcon extends StatelessWidget {
  const _CardIcon(
    this.icon, {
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
        dimension: 40,
        child: Icon(icon, size: 20, color: foreground),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.icon,
    required this.title,
    required this.details,
    this.progress,
    this.action,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final List<String> details;

  /// `null` khi không đo được, như lúc giải nén.
  final double? progress;
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _Card(
      onTap: onTap,
      child: Column(
        spacing: 10,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              _CardIcon(
                icon,
                background: scheme.secondaryContainer,
                foreground: scheme.onSecondaryContainer,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(
                      details.join(' · '),
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
          LinearProgressIndicator(
            value: progress,
            minHeight: 12,
            borderRadius: BorderRadius.circular(AppRadius.small),
            color: scheme.secondary,
            backgroundColor: scheme.primaryContainer,
            // Tiêu đề đã đọc phần trăm.
            semanticsLabel: title,
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.onRetry,
    required this.onTap,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _Card(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              _CardIcon(
                Icons.warning_amber_outlined,
                background: scheme.errorContainer,
                foreground: scheme.onErrorContainer,
              ),
              Expanded(
                child: Text(message, style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          AppButton(
            label: AppLocalizations.of(context).voicePackRetry,
            icon: Icons.refresh,
            size: AppButtonSize.medium,
            onPressed: onRetry,
          ),
        ],
      ),
    );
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
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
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
                    Icon(icon, color: color, size: 20),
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
