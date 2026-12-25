import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../app/ui_preferences.dart';
import '../../core/device/device_memory.dart';
import '../../core/device/network.dart';
import '../../core/device/notification_permission.dart';
import '../../core/models/model_manifest.dart';
import '../../core/models/voice_pack_status.dart';
import '../../domain/voice_pack.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import 'voice_pack_controller.dart';
import 'voice_pack_labels.dart';

/// Chọn gói giọng để tải. Mở ở bước cuối của giới thiệu và từ banner ở Thư
/// viện.
class VoicePackScreen extends ConsumerStatefulWidget {
  const VoicePackScreen({this.isOnboarding = false, super.key});

  final bool isOnboarding;

  @override
  ConsumerState<VoicePackScreen> createState() => _VoicePackScreenState();
}

class _VoicePackScreenState extends ConsumerState<VoicePackScreen> {
  VoicePack _selected = VoicePack.standard;
  bool _starting = false;

  Future<void> _download() async {
    if (_starting) return;
    _starting = true;
    try {
      final pack = _selected;
      // Hỏi lại lúc bấm vì mạng có thể vừa đổi.
      final network = await ref.read(networkMonitorProvider).current();
      if (!mounted) return;
      // Chưa có mạng hoặc không rõ loại mạng thì chưa ai đồng ý dùng dữ liệu di
      // động, nên chỉ tải khi có Wi-Fi.
      var allowMobile = false;
      if (network == NetworkType.mobile) {
        final l10n = AppLocalizations.of(context);
        final choice = await showChoiceDialog(
          context,
          icon: Icons.signal_cellular_alt,
          title: l10n.voicePackMobileDialogTitle(_info(pack).sizeMb),
          message: l10n.voicePackMobileDialogMessage,
          primary: (label: l10n.voicePackMobileDialogWait, value: false),
          secondary: (label: l10n.voicePackMobileDialogNow, value: true),
        );
        if (choice == null || !mounted) return;
        allowMobile = choice;
      }
      final downloads = ref.read(voicePackDownloadsProvider);
      final askPermission = ref.read(requestNotificationPermissionProvider);
      context.go(AppRoutes.library);
      // Từ chối thông báo thì vẫn tải, chỉ không thấy tiến trình ngoài app.
      await (
        downloads.request(pack, allowMobile: allowMobile),
        askPermission(),
      ).wait;
    } finally {
      _starting = false;
    }
  }

  /// Số của manifest, hoặc số ghi sẵn khi chưa đọc được.
  ({int sizeMb, int voiceCount}) _info(VoicePack pack) {
    final package = ref.read(modelManifestProvider).value?.find(pack.modelId);
    return package == null
        ? (sizeMb: pack.sizeMb, voiceCount: pack.voiceCount)
        : (
            sizeMb: (package.size / bytesPerMb).ceil(),
            voiceCount: package.voiceIds.length,
          );
  }

  Future<void> _postpone() async {
    final canceled = ref.read(voicePackDownloadsProvider).cancelRequest();
    final saved = ref.read(uiPreferencesProvider).postponeVoicePack();
    context.go(AppRoutes.library);
    await (canceled, saved).wait;
  }

  Future<void> _toggleSample(VoicePack pack) async {
    final ok = await ref.read(samplePlaybackProvider.notifier).toggle(pack);
    if (ok || !mounted) return;
    showAppToast(context, AppLocalizations.of(context).voicePackSampleFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final recommended = recommendedVoicePack(
      ref.watch(deviceRamMbProvider).value,
    );
    final playing = ref.watch(samplePlaybackProvider);
    ref.watch(modelManifestProvider);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppBackgrounds.of(context).purple),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          centerTitle: false,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.voicePackTitle,
              style: theme.textTheme.headlineSmall,
            ),
          ),
        ),
        body: RadioGroup<VoicePack>(
          groupValue: _selected,
          onChanged: (pack) => setState(() => _selected = pack ?? _selected),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            children: [
              Text(
                widget.isOnboarding
                    ? l10n.voicePackSubtitleOnboarding
                    : l10n.voicePackSubtitle,
                // Màu chữ phụ trên nền tím chỉ đạt tương phản 4,43:1.
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              for (final pack in VoicePack.values) ...[
                _PackCard(
                  pack: pack,
                  info: _info(pack),
                  selected: pack == _selected,
                  recommended: pack == recommended,
                  playing: pack == playing,
                  onSelect: () => setState(() => _selected = pack),
                  onToggleSample: () => _toggleSample(pack),
                ),
                const SizedBox(height: AppSpacing.screen),
              ],
              _NetworkInfo(ref.watch(networkTypeProvider).value),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.xs,
            AppSpacing.screen,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: [
              AppButton(
                label: l10n.voicePackDownload(
                  _selected.name(l10n),
                  _info(_selected).sizeMb,
                ),
                icon: Icons.download_outlined,
                size: AppButtonSize.large,
                onPressed: _download,
              ),
              AppButton(
                label: l10n.voicePackLater,
                variant: AppButtonVariant.ghost,
                size: AppButtonSize.medium,
                onPressed: _postpone,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.pack,
    required this.info,
    required this.selected,
    required this.recommended,
    required this.playing,
    required this.onSelect,
    required this.onToggleSample,
  });

  final VoicePack pack;
  final ({int sizeMb, int voiceCount}) info;
  final bool selected;
  final bool recommended;
  final bool playing;
  final VoidCallback onSelect;
  final VoidCallback onToggleSample;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (soft, onSoft) = switch (pack) {
      VoicePack.standard => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      VoicePack.light => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
    };
    final radius = BorderRadius.circular(AppRadius.card);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: AppElevation.of(context).card,
          ),
          child: Material(
            color: scheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: 2,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onSelect,
              // Trình đọc màn hình chọn gói bằng nút radio bên dưới.
              excludeFromSemantics: true,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    MergeSemantics(
                      child: Row(
                        spacing: AppSpacing.sm,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: soft,
                              borderRadius: BorderRadius.circular(
                                AppRadius.small,
                              ),
                            ),
                            child: SizedBox.square(
                              dimension: 48,
                              child: Icon(Icons.graphic_eq, color: onSoft),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pack.name(l10n),
                                  style: theme.textTheme.titleLarge,
                                ),
                                Text(
                                  pack.message(l10n),
                                  style: theme.textTheme.bodySmall!.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Radio<VoicePack>(value: pack),
                        ],
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final label in [
                              l10n.voicePackSize(info.sizeMb),
                              l10n.voicePackVoices(info.voiceCount),
                              pack.accentLabel(l10n),
                            ])
                              _Pill(
                                label: label,
                                background: soft,
                                foreground: onSoft,
                              ),
                          ],
                        ),
                        AppButton(
                          label: playing
                              ? l10n.voicePackStopSample
                              : l10n.voicePackPlaySample,
                          icon: playing ? Icons.stop : Icons.play_arrow,
                          variant: AppButtonVariant.secondary,
                          size: AppButtonSize.small,
                          onPressed: onToggleSample,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (recommended)
          Positioned(
            top: 0,
            right: AppSpacing.md,
            child: FractionalTranslation(
              translation: const Offset(0, -0.5),
              // Nhãn nằm trên mép thẻ, lớn quá sẽ che tên gói.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: _Pill(
                  label: l10n.voicePackRecommended,
                  background: scheme.tertiaryContainer,
                  foreground: scheme.onTertiaryContainer,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall!
              .copyWith(color: foreground, letterSpacing: 0),
        ),
      ),
    );
  }
}

class _NetworkInfo extends StatelessWidget {
  const _NetworkInfo(this.network);

  /// `null` khi chưa đọc xong.
  final NetworkType? network;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (icon, title) = switch (network) {
      NetworkType.wifi => (Icons.wifi, l10n.voicePackWifiTitle),
      NetworkType.mobile => (
        Icons.signal_cellular_alt,
        l10n.voicePackMobileTitle,
      ),
      NetworkType.offline => (Icons.wifi_off, l10n.voicePackOfflineTitle),
      NetworkType.unknown || null => (Icons.info_outline, null),
    };
    final good = network == NetworkType.wifi;
    final foreground = good
        ? scheme.onTertiaryContainer
        : scheme.onSecondaryContainer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: good ? scheme.tertiaryContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Icon(icon, color: foreground),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (title != null)
                      TextSpan(
                        text: '$title ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    TextSpan(text: l10n.voicePackNetworkMessage),
                  ],
                ),
                style: theme.textTheme.bodySmall!.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
