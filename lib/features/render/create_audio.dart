import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/device/notification_permission.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/render/render_queue.dart';
import '../../data/providers.dart';
import '../../domain/lesson_check.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../editor/editor_parts.dart' show tooLongMessage;
import '../editor/lesson_settings_sheet.dart';

/// Bấm "Tạo âm thanh" ở màn soạn: lưu bằng [save], kiểm chữ vừa
/// lưu, đưa bài vào hàng đợi rồi mở màn tiến trình. Chữ đó có tag sai thì gọi
/// [onTagProblem]; câu dẫn có tag sai thì mở bảng cài đặt ở ô đó. Bài đang tạo thì chỉ mở lại màn đó.
Future<void> createAudio(
  BuildContext context,
  WidgetRef ref,
  int projectId, {
  required Future<bool> Function() save,
  required VoidCallback onTagProblem,
}) async {
  final l10n = AppLocalizations.of(context);
  FocusManager.instance.primaryFocus?.unfocus();
  final isSaved = await save();
  // Bấm hai lần trong lúc chờ lưu thì lần đầu đã mở màn tiến trình.
  if (!context.mounted || isRenderScreenShowing(projectId)) return;
  if (!isSaved) return showAppToast(context, l10n.editorNotSaved);
  final LessonProblem? problem;
  try {
    final project = await ref
        .read(projectRepositoryProvider)
        .findById(projectId);
    final characters = await ref
        .read(characterRepositoryProvider)
        .getByProject(projectId);
    final lines = await ref
        .read(segmentRepositoryProvider)
        .getByProject(projectId);
    problem = await checkLesson(
      [for (final line in lines) line.content],
      announcements: [
        ...?project?.settings.exam.announcements(characters.length).values,
      ],
    );
  } on Exception {
    if (context.mounted) showAppToast(context, l10n.libraryErrorMessage);
    return;
  }
  if (!context.mounted || isRenderScreenShowing(projectId)) return;
  switch (problem) {
    case LessonTagProblems():
      return onTagProblem();
    case LessonAnnouncementProblems():
      return showLessonSettingsSheet(context, projectId, showProblem: true);
    case LessonNothingToRead():
      return showAppToast(context, l10n.editorCreateEmpty);
    case LessonTooLong(:final wordCount):
      return showAppToast(context, tooLongMessage(l10n, wordCount));
    case null:
  }
  if (ref.read(activeVoicePackProvider) == null) {
    // Chỉ đổi khoảng nghỉ thì không cần gói giọng nào.
    final pack = await ref
        .read(projectAudioRepositoryProvider)
        .findPackForMix(projectId);
    if (!context.mounted || isRenderScreenShowing(projectId)) return;
    if (pack == null) {
      return showAppToast(
        context,
        l10n.renderFailedNoVoice,
        action: (
          label: l10n.voicePackMissingAction,
          onPressed: () => context.push(AppRoutes.voicePacks),
        ),
      );
    }
  }
  ref.read(renderQueueProvider.notifier).start(projectId);
  openRenderScreen(ref.read(routerProvider), projectId);
  // Từ chối thì bài vẫn được tạo, chỉ không có thông báo.
  unawaited(
    ref.read(requestNotificationPermissionProvider)().catchError((Object _) {}),
  );
}

/// Màn tiến trình đang mở, để biết giáo viên có đang nhìn thấy nó không.
abstract interface class RenderScreenHandle {
  int get projectId;

  /// Không bị màn khác che. Hộp thoại của chính màn đó thì không tính.
  bool get isShowing;

  /// Bài vừa tạo xong đã được mở nghe ở màn khác, nên không tự mở lần nữa.
  void lessonOpened();
}

final _screens = <RenderScreenHandle>{};

/// Các bài vừa được mở màn tiến trình mà màn chưa kịp vẽ.
final _opening = <int>{};

bool isRenderScreenShowing(int projectId) =>
    _opening.contains(projectId) ||
    _screens.any((s) => s.projectId == projectId && s.isShowing);

/// Không làm gì khi giáo viên đang ở màn đó. Màn bị che thì mở thêm một màn ở
/// trên, không đóng những gì đang mở.
void openRenderScreen(GoRouter router, int projectId) {
  if (isRenderScreenShowing(projectId)) return;
  _opening.add(projectId);
  unawaited(router.push(AppRoutes.render(projectId)));
}

/// Mở màn nghe từ thông báo tạo xong.
void openLesson(GoRouter router, int projectId) {
  for (final screen in _screens) {
    if (screen.projectId == projectId) screen.lessonOpened();
  }
  unawaited(router.push(AppRoutes.player(projectId)));
}

/// Màn tiến trình gọi khi mở và khi đóng.
void renderScreenOpened(RenderScreenHandle screen) {
  _opening.remove(screen.projectId);
  _screens.add(screen);
}

void renderScreenClosed(RenderScreenHandle screen) => _screens.remove(screen);
