import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/audio/audio_cache.dart';
import '../../core/device/network.dart';
import '../../core/device/notification_permission.dart';
import '../../core/models/model_manifest.dart';
import '../../core/models/voice_pack_status.dart';
import '../../domain/voice_pack.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_pill.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import 'storage_use.dart';
import 'voice_pack_banner.dart';
import 'voice_pack_labels.dart';
import 'voice_pack_parts.dart';

int _toMb(int bytes) => (bytes / bytesPerMb).ceil();

/// Quản lý gói đã tải: dung lượng, gói mặc định, tải, cập nhật, xoá gói và xoá
/// cache audio. Mở từ Cài đặt.
class ManageVoicePacksScreen extends ConsumerStatefulWidget {
  const ManageVoicePacksScreen({super.key});

  @override
  ConsumerState<ManageVoicePacksScreen> createState() =>
      _ManageVoicePacksScreenState();
}

class _ManageVoicePacksScreenState
    extends ConsumerState<ManageVoicePacksScreen> {
  /// Đang hỏi hoặc đang làm một việc; chặn bấm hai lần.
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Tải gói chưa có, hoặc bản mới của gói đã cài.
  Future<void> _download(VoicePack pack) async {
    final allowMobile = await askAllowMobile(
      context,
      ref.read(networkMonitorProvider),
      sizeMb: pack.info(ref.read(modelManifestProvider).value).sizeMb,
    );
    if (allowMobile == null || !mounted) return;
    // Không đợi: gói vẫn xoá hay đổi mặc định được trong lúc nối máy chủ.
    unawaited(
      ref
          .read(voicePackDownloadsProvider)
          .request(pack, allowMobile: allowMobile),
    );
    unawaited(ref.read(requestNotificationPermissionProvider)());
  }

  Future<void> _setDefault(VoicePack pack) async {
    final l10n = AppLocalizations.of(context);
    final downloads = ref.read(voicePackDownloadsProvider);
    final current = downloads.defaultPack;
    if (current == null) return;
    final confirmed = await showConfirmDialog(
      context,
      icon: Icons.swap_horiz,
      title: l10n.packsSetDefaultDialogTitle(pack.name(l10n)),
      message: l10n.packsSetDefaultDialogMessage(
        current.name(l10n),
        pack.name(l10n),
      ),
      confirmLabel: l10n.packsSetDefaultConfirm,
    );
    if (confirmed) await downloads.setDefault(pack);
  }

  Future<void> _delete(VoicePack pack) async {
    final l10n = AppLocalizations.of(context);
    final downloads = ref.read(voicePackDownloadsProvider);
    final other = downloads.installed.where((p) => p != pack).firstOrNull;
    final confirmed = await showConfirmDialog(
      context,
      icon: Icons.delete_outline,
      title: l10n.packsDeleteDialogTitle(pack.name(l10n)),
      message: switch (other) {
        null => l10n.packsDeleteLastMessage,
        _ when downloads.defaultPack != pack => l10n.packsDeleteMessage,
        final other => l10n.packsDeleteDefaultMessage(
          other.name(l10n),
          pack.name(l10n),
        ),
      },
      confirmLabel: l10n.packsDelete,
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await downloads.remove(pack);
    } on FileSystemException {
      if (mounted) showAppToast(context, l10n.packsDeleteFailed);
    }
  }

  Future<void> _clearCache() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      icon: Icons.delete_outline,
      title: l10n.cacheClearDialogTitle,
      message: l10n.cacheClearDialogMessage,
      confirmLabel: l10n.cacheClearConfirm,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await (await ref.read(audioCacheStoreProvider.future)).clear();
    } on Exception {
      if (mounted) showAppToast(context, l10n.cacheClearFailed);
    }
    if (mounted) ref.invalidate(storageUseProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = ref.watch(voicePackStatusProvider);
    final downloads = ref.watch(voicePackDownloadsProvider);
    final manifest = ref.watch(modelManifestProvider).value;
    final storage = ref.watch(storageUseProvider).value;
    final cacheMb = storage == null ? null : _toMb(storage.cache);
    // Yêu cầu mới thay yêu cầu cũ, nên không cho bỏ phần đang tải vì bấm nhầm.
    final canRequest = switch (status) {
      VoicePackDownloading() ||
      VoicePackPaused() ||
      VoicePackInstalling() => false,
      _ => !_busy,
    };
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppBackgrounds.of(context).green),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          centerTitle: false,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(l10n.packsTitle, style: theme.textTheme.headlineSmall),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.lg,
          ),
          children: [
            Text(l10n.packsSubtitle, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            _StorageCard(storage),
            for (final pack in VoicePack.values) ...[
              const SizedBox(height: AppSpacing.md),
              _PackCard(
                pack: pack,
                installed: downloads.installedPackage(pack),
                installedBytes: storage?.packs[pack],
                manifest: manifest,
                isDefault: downloads.defaultPack == pack,
                requested: status.requested == pack,
                onDownload: canRequest
                    ? () => _run(() => _download(pack))
                    : null,
                onSetDefault: _busy
                    ? null
                    : () => _run(() => _setDefault(pack)),
                onDelete: _busy ? null : () => _run(() => _delete(pack)),
              ),
              if (status.requested == pack) ...[
                const SizedBox(height: AppSpacing.sm),
                const VoicePackBanner(),
              ],
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.xs,
            AppSpacing.screen,
            AppSpacing.lg,
          ),
          child: AppButton(
            label: cacheMb == null
                ? l10n.cacheClear
                : l10n.cacheClearSize(cacheMb),
            icon: Icons.delete_outline,
            variant: AppButtonVariant.outline,
            onPressed: _busy || (cacheMb ?? 0) == 0
                ? null
                : () => _run(_clearCache),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.highlighted = false});

  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: highlighted
            ? Border.all(color: scheme.primary, width: 2)
            : Border.all(color: AppColors.of(context).cardBorder),
        boxShadow: AppElevation.of(context).card,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: child,
      ),
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard(this.storage);

  /// `null` khi chưa đo xong.
  final StorageUse? storage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final voices = storage?.packs.values
        .map(_toMb)
        .fold<int>(0, (sum, size) => sum + size);
    final cache = storage == null ? null : _toMb(storage!.cache);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              Text(l10n.packsStorageTitle, style: theme.textTheme.titleMedium),
              if (voices != null && cache != null)
                Text(
                  l10n.packsSizeMb(voices + cache),
                  style: theme.textTheme.titleLarge,
                ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: ColoredBox(
              color: scheme.primaryContainer,
              child: SizedBox(
                height: 14,
                child: Row(
                  spacing: 3,
                  children: [
                    for (final (size, color) in [
                      (voices ?? 0, scheme.primary),
                      (cache ?? 0, scheme.secondary),
                    ])
                      if (size > 0)
                        Expanded(
                          flex: size,
                          child: ColoredBox(
                            color: color,
                            child: const SizedBox.expand(),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
          if (voices != null && cache != null)
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xxs,
              children: [
                _Legend(l10n.packsStorageVoices(voices), scheme.primary),
                _Legend(l10n.packsStorageCache(cache), scheme.secondary),
              ],
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppSpacing.xxs),
          ),
          child: const SizedBox.square(dimension: 10),
        ),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodySmall!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.pack,
    required this.installed,
    required this.installedBytes,
    required this.manifest,
    required this.isDefault,
    required this.requested,
    required this.onDownload,
    required this.onSetDefault,
    required this.onDelete,
  });

  final VoicePack pack;

  /// Bản đang cài, `null` khi chưa tải.
  final ModelPackage? installed;
  final int? installedBytes;
  final ModelManifest? manifest;
  final bool isDefault;

  /// Đang tải gói này; tiến trình hiện ở thẻ bên dưới.
  final bool requested;
  final VoidCallback? onDownload;
  final VoidCallback? onSetDefault;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final installed = this.installed;
    final info = pack.info(manifest);
    final available = manifest?.find(pack.modelId);
    final update =
        installed != null &&
            available != null &&
            !requested &&
            available.isNewerThan(installed)
        ? available
        : null;
    final details = installed == null
        ? [
            l10n.voicePackVoices(info.voiceCount),
            l10n.packsSizeMb(info.sizeMb),
            l10n.packsNotInstalled,
          ]
        : [
            l10n.packsVersion(installed.version),
            l10n.voicePackVoices(installed.voiceIds.length),
            if (installedBytes case final bytes?)
              l10n.packsSizeMb(_toMb(bytes)),
          ];
    return _Card(
      highlighted: isDefault,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              VoicePackIcon(pack),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      children: [
                        Text(
                          pack.name(l10n),
                          style: theme.textTheme.titleLarge,
                        ),
                        if (isDefault)
                          AppPill(
                            label: l10n.packsDefault,
                            background: scheme.primaryContainer,
                            foreground: scheme.onPrimaryContainer,
                          ),
                      ],
                    ),
                    Text(
                      details.join(' · '),
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (update != null)
            _UpdateRow(version: update.version, onUpdate: onDownload),
          if (installed != null)
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                if (!isDefault)
                  AppButton(
                    label: l10n.packsSetDefault,
                    variant: AppButtonVariant.soft,
                    size: AppButtonSize.small,
                    onPressed: onSetDefault,
                  ),
                TextButton.icon(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: Text(l10n.packsDelete),
                ),
              ],
            )
          else if (!requested)
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: l10n.packsDownload,
                icon: Icons.download_outlined,
                size: AppButtonSize.small,
                onPressed: onDownload,
              ),
            ),
        ],
      ),
    );
  }
}

class _UpdateRow extends StatelessWidget {
  const _UpdateRow({required this.version, required this.onUpdate});

  final String version;
  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.xs,
          children: [
            Text(
              l10n.packsUpdateAvailable(version),
              style: theme.textTheme.labelMedium!.copyWith(
                color: scheme.onTertiaryContainer,
              ),
            ),
            AppButton(
              label: l10n.packsUpdate,
              variant: AppButtonVariant.success,
              size: AppButtonSize.small,
              onPressed: onUpdate,
            ),
          ],
        ),
      ),
    );
  }
}
