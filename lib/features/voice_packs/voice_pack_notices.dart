import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/voice_pack_status.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';

/// Báo khi cài xong gói giọng, dù giáo viên đang ở màn nào.
class VoicePackNotices extends ConsumerWidget {
  const VoicePackNotices({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(voicePackStatusProvider, (previous, next) {
      if (previous is VoicePackInstalling && next is VoicePackReady) {
        showAppToast(
          context,
          AppLocalizations.of(context).voicePackReady(next.voiceCount),
        );
      }
    });
    return child;
  }
}
