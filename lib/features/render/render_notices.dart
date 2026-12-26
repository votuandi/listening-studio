import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/render/render_queue.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import 'create_audio.dart';

/// Báo tạo xong hay hỏng khi giáo viên đang ở màn khác, kể cả màn nằm trên màn
/// tiến trình.
class RenderNotices extends ConsumerWidget {
  const RenderNotices({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(renderQueueProvider, (previous, next) {
      for (final MapEntry(key: projectId, value: status) in next.entries) {
        if (identical(previous?[projectId], status)) continue;
        if (isRenderScreenShowing(projectId)) continue;
        final l10n = AppLocalizations.of(context);
        final GoRouter router = ref.read(routerProvider);
        switch (status) {
          case RenderDone(:final title):
            showAppToast(
              context,
              l10n.renderDoneNotice(title),
              action: (
                label: l10n.renderOpen,
                onPressed: () => router.push(AppRoutes.player(projectId)),
              ),
            );
          case RenderFailed(:final title?):
            showAppToast(
              context,
              l10n.renderFailedNotice(title),
              action: (
                label: l10n.renderView,
                onPressed: () => openRenderScreen(router, projectId),
              ),
            );
          case RenderFailed() || RenderWaiting() || RenderRunning():
            break;
        }
      }
    });
    return child;
  }
}
