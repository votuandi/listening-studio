import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/device/notification_permission.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/render/render_queue.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';

/// Bấm "Tạo âm thanh" ở màn soạn: lưu bằng [save], đưa bài vào hàng đợi rồi mở
/// màn tiến trình. Bài đang tạo thì chỉ mở lại màn đó.
Future<void> createAudio(
  BuildContext context,
  WidgetRef ref,
  int projectId, {
  required Future<bool> Function() save,
}) async {
  final l10n = AppLocalizations.of(context);
  if (ref.read(activeVoicePackProvider) == null) {
    return showAppToast(
      context,
      l10n.renderFailedNoVoice,
      action: (
        label: l10n.voicePackMissingAction,
        onPressed: () => context.push(AppRoutes.voicePacks),
      ),
    );
  }
  FocusManager.instance.primaryFocus?.unfocus();
  final isSaved = await save();
  // Bấm hai lần trong lúc chờ lưu thì lần đầu đã mở màn tiến trình.
  if (!context.mounted || _openRenderScreens.contains(projectId)) return;
  if (!isSaved) return showAppToast(context, l10n.editorNotSaved);
  ref.read(renderQueueProvider.notifier).start(projectId);
  openRenderScreen(ref.read(routerProvider), projectId);
  // Từ chối thì bài vẫn được tạo, chỉ không có thông báo.
  unawaited(
    ref.read(requestNotificationPermissionProvider)().catchError((Object _) {}),
  );
}

/// Các bài đang mở màn tiến trình, tính từ lúc bấm chứ không đợi màn vẽ xong.
final _openRenderScreens = <int>{};

bool isRenderScreenOpen(int projectId) =>
    _openRenderScreens.contains(projectId);

void openRenderScreen(GoRouter router, int projectId) {
  if (!_openRenderScreens.add(projectId)) return;
  unawaited(router.push(AppRoutes.render(projectId)));
}

/// Màn tiến trình gọi khi đóng.
void renderScreenClosed(int projectId) => _openRenderScreens.remove(projectId);
