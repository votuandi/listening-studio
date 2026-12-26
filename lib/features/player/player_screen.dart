import 'dart:async';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/audio/lesson_player.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';
import '../../ui/warning_box.dart';
import '../editor/project_voices.dart';
import '../library/library_labels.dart';
import 'lesson_controller.dart';
import 'transcript_view.dart';
import 'wave_seek_bar.dart';

/// Nghe bài đã tạo: phát ngay khi mở, tiếp từ chỗ nghe dở. Rời màn thì dừng;
/// khoá máy hoặc sang app khác thì vẫn phát.
///
/// Nút "Xuất file" đặt ở đáy màn, thêm cùng US-33.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen(this.projectId, {super.key});

  final int projectId;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  LessonController get _controller =>
      ref.read(lessonControllerProvider(widget.projectId).notifier);

  @override
  void initState() {
    super.initState();
    // Đang dựng màn thì chưa được đổi provider.
    scheduleMicrotask(() {
      if (mounted) unawaited(_controller.start());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final project = ref.watch(projectProvider(widget.projectId)).value;
    final lesson = ref.watch(lessonProvider(widget.projectId));
    ref.listen(
      lessonControllerProvider(widget.projectId).select((s) => s.hasFailed),
      (_, hasFailed) {
        if (hasFailed) showAppToast(context, l10n.playerFailed);
      },
    );
    final detail = switch (lesson) {
      AsyncData(
        value: (:final timeline, directory: _, wavPath: _, position: _),
      ) =>
        () {
          final duration = minutesSeconds(timeline.duration);
          final speakers = {
            for (final sentence in timeline.sentences) ?sentence.characterId,
          };
          final plays = timeline.playStarts.length;
          return switch ((speakers.length, plays > 1)) {
            (0, false) => l10n.playerPassageDetail(duration),
            (0, true) => l10n.playerPassagePlaysDetail(plays, duration),
            (final count, false) => l10n.playerDialogueDetail(count, duration),
            (final count, true) => l10n.playerDialoguePlaysDetail(
              count,
              plays,
              duration,
            ),
          };
        }(),
      _ => null,
    };
    return PopScope(
      // Tắt tiếng ngay khi bấm Back, không đợi hiệu ứng đóng màn.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _controller.leave();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppBackgrounds.of(context).purple),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            // Nội dung cuộn bên dưới không đổi màu thanh tiêu đề.
            scrolledUnderElevation: 0,
            toolbarHeight: AppSize.editorToolbar,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  project?.title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (detail != null)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          body: SafeArea(
            top: false,
            child: switch (lesson) {
              AsyncData(value: final lesson?) => _lesson(lesson),
              AsyncData() || AsyncError() => Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.screen),
                  child: EmptyState(
                    icon: Icons.graphic_eq,
                    title: l10n.playerMissingTitle,
                    message: l10n.playerMissingMessage,
                  ),
                ),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ),
    );
  }

  Widget _lesson(Lesson lesson) {
    final l10n = AppLocalizations.of(context);
    final Timeline(:sentences, :transcript) = lesson.timeline;
    // Mỗi câu một lần, dù bài phát mấy lần.
    final rows = [for (final row in transcript) sentences[row.first]];
    final body = rows.where((s) => s.part == LessonPart.body);
    final unknown = [
      for (final sentence in rows)
        if (sentence.part != LessonPart.body &&
            sentence.unknownWords.isNotEmpty)
          l10n.playerUnknownAnnouncement(sentence.unknownWords.join(', ')),
      for (final (i, sentence) in body.indexed)
        if (sentence.unknownWords.isNotEmpty)
          l10n.playerUnknownSentence(i + 1, sentence.unknownWords.join(', ')),
    ];
    final controls = _Controls(projectId: widget.projectId, lesson: lesson);
    final transcriptView = TranscriptView(
      projectId: widget.projectId,
      timeline: lesson.timeline,
      header: unknown.isEmpty
          ? null
          : WarningBox([l10n.playerUnknownWords, ...unknown].join('\n')),
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth > constraints.maxHeight
          // Máy nằm ngang: hai cột, không thì transcript chỉ còn một dòng.
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: SingleChildScrollView(child: controls)),
                Expanded(child: transcriptView),
              ],
            )
          : Column(
              children: [
                controls,
                Expanded(child: transcriptView),
              ],
            ),
    );
  }
}

/// Thẻ điều khiển: thanh tua, phát, tua 5 giây và tốc độ nghe.
class _Controls extends ConsumerWidget {
  const _Controls({required this.projectId, required this.lesson});

  final int projectId;
  final Lesson lesson;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = lessonControllerProvider(projectId);
    final controller = ref.read(provider.notifier);
    final timeline = lesson.timeline;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xxs,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.navBar),
          border: Border.all(color: AppColors.of(context).cardBorder),
          boxShadow: AppElevation.of(context).card,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              WaveSeekBar(
                position: controller.position,
                duration: timeline.duration,
                peaks:
                    ref.watch(lessonPeaksProvider(lesson.wavPath)).value ??
                    const [],
                turnStarts: timeline.turnStarts,
                playStarts: timeline.playStarts,
                playAt: timeline.playAt,
                onSeek: controller.seek,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.sm,
                children: [
                  _SpeedMenu(projectId),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.md,
                    children: [
                      _SkipButton(
                        icon: Icons.replay_5,
                        tooltip: l10n.playerBack,
                        onPressed: () => controller.skip(-lessonSkip),
                      ),
                      _PlayButton(projectId),
                      _SkipButton(
                        icon: Icons.forward_5,
                        tooltip: l10n.playerForward,
                        onPressed: () => controller.skip(lessonSkip),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends ConsumerWidget {
  const _PlayButton(this.projectId);

  final int projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = lessonControllerProvider(projectId);
    final controller = ref.read(provider.notifier);
    final isPlaying = ref.watch(provider.select((s) => s.isPlaying));
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: AppElevation.of(context).buttonPrimary,
      ),
      child: IconButton.filled(
        onPressed: isPlaying ? controller.pause : controller.play,
        tooltip: isPlaying ? l10n.playerPause : l10n.playerPlay,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppSize.playLarge),
          shape: const CircleBorder(),
        ),
        iconSize: 36,
        icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.button),
        boxShadow: AppElevation.of(context).buttonOutline,
      ),
      child: IconButton.outlined(
        onPressed: onPressed,
        tooltip: tooltip,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(AppSize.buttonMedium),
          backgroundColor: scheme.surface,
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
        icon: Icon(icon),
      ),
    );
  }
}

/// Tốc độ lúc nghe; tốc độ đọc của bài là của US-26.
class _SpeedMenu extends ConsumerWidget {
  const _SpeedMenu(this.projectId);

  final int projectId;

  static const _speeds = [0.75, 0.9, 1.0, 1.1, 1.25];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = lessonControllerProvider(projectId);
    final speed = ref.watch(provider.select((s) => s.speed));
    return MenuAnchor(
      menuChildren: [
        for (final option in _speeds)
          RadioMenuButton<double>(
            value: option,
            groupValue: speed,
            onChanged: (_) => ref.read(provider.notifier).setSpeed(option),
            child: Text(l10n.playerSpeed('$option')),
          ),
      ],
      builder: (context, menu, _) => OutlinedButton(
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        child: Text(
          l10n.playerSpeed('$speed'),
          semanticsLabel: l10n.playerSpeedLabel('$speed'),
        ),
      ),
    );
  }
}
