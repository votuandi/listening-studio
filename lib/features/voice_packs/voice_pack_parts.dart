import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/device/network.dart';
import '../../domain/voice_pack.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/confirm_dialog.dart';
import 'voice_pack_labels.dart';

/// Hỏi trước khi tải bằng dữ liệu di động. Trả về giá trị cho `allowMobile`,
/// hoặc `null` khi giáo viên đóng hộp thoại.
Future<bool?> askAllowMobile(
  BuildContext context,
  NetworkMonitor monitor, {
  required int sizeMb,
}) async {
  // Hỏi lại lúc bấm vì mạng có thể vừa đổi.
  final network = await monitor.current();
  // Chưa có mạng hoặc không rõ loại mạng thì chưa ai đồng ý dùng dữ liệu di
  // động, nên chỉ tải khi có Wi-Fi.
  if (network != NetworkType.mobile) return false;
  if (!context.mounted) return null;
  final l10n = AppLocalizations.of(context);
  return showChoiceDialog(
    context,
    icon: Icons.signal_cellular_alt,
    title: l10n.voicePackMobileDialogTitle(sizeMb),
    message: l10n.voicePackMobileDialogMessage,
    primary: (label: l10n.voicePackMobileDialogWait, value: false),
    secondary: (label: l10n.voicePackMobileDialogNow, value: true),
  );
}

class VoicePackIcon extends StatelessWidget {
  const VoicePackIcon(this.pack, {super.key});

  final VoicePack pack;

  @override
  Widget build(BuildContext context) {
    final colors = pack.colors(Theme.of(context).colorScheme);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: SizedBox.square(
        dimension: 48,
        child: Icon(Icons.graphic_eq, color: colors.foreground),
      ),
    );
  }
}

class VoicePackPill extends StatelessWidget {
  const VoicePackPill({
    required this.label,
    required this.background,
    required this.foreground,
    super.key,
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
