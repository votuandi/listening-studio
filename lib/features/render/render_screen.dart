import 'dart:async';
import 'dart:math';

import 'package:audio_mix/audio_mix.dart' show LessonPart;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/render/lesson_renderer.dart';
import '../../core/render/render_queue.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/character_avatar.dart';
import '../../ui/confirm_dialog.dart';
import '../../ui/empty_state.dart';
import '../../ui/tts_error_message.dart';
import '../editor/dialogue_controller.dart';
import '../editor/project_voices.dart';
import '../library/library_labels.dart';
import '../voices/voice_tile.dart';
import 'create_audio.dart';

/// Tiến trình tạo bài nghe. Rời màn thì việc tạo vẫn chạy; tạo xong thì màn này
/// nhường chỗ cho màn nghe.
class RenderScreen extends ConsumerStatefulWidget {
  const RenderScreen(this.projectId, {super.key});

  final int projectId;

  @override
  ConsumerState<RenderScreen> createState() => _RenderScreenState();
}

class _RenderScreenState extends ConsumerState<RenderScreen>
    implements RenderScreenHandle {
  bool _isLeaving = false;
  bool _isClosed = false;

  /// Kết quả đã được mở nghe ở màn khác.
  RenderStatus? _opened;

  /// Hộp thoại "Dừng tạo?" đang mở.
  Route<Object?>? _dialog;

  @override
  int get projectId => widget.projectId;

  @override
  void lessonOpened() => _opened = ref.read(renderQueueProvider)[projectId];

  @override
  bool get isShowing {
    if (!mounted || _isClosed) return false;
    if (_isLeaving) return true;
    final route = ModalRoute.of(context);
    final top = _topRoute;
    if (top != route && (_dialog == null || top != _dialog)) return false;
    // Màn vừa được mở mà chưa vẽ thì mới có trong cấu hình của router.
    final page = GoRouter.of(context).routerDelegate.currentConfiguration;
    final settings = route?.settings;
    return settings is Page && settings.key == page.last.pageKey;
  }

  Route<Object?>? get _topRoute {
    Route<Object?>? top;
    // Chỉ xem route trên cùng, không đóng gì.
    Navigator.of(context).popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  @override
  void initState() {
    super.initState();
    renderScreenOpened(this);
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  /// Màn đã đóng từ lúc bấm Back, dù còn sống đến khi hiệu ứng chạy hết (app ra
  /// nền thì có thể rất lâu).
  void _close() {
    if (_isClosed) return;
    _isClosed = true;
    renderScreenClosed(this);
  }

  /// Job kết thúc thì đóng hộp thoại dừng và chuyển sang màn nghe, hoặc quay
  /// lại khi không còn gì để theo dõi. Có màn khác nằm trên thì không đụng tới
  /// màn đó; [build] gọi lại khi giáo viên quay về.
  void _follow() {
    if (!mounted || _isLeaving || !isShowing) return;
    final status = ref.read(renderQueueProvider)[projectId];
    if (status is RenderWaiting || status is RenderRunning) return;
    if (_dialog != null && _topRoute == _dialog) {
      Navigator.of(context).pop(false);
    }
    switch (status) {
      // Vừa nghe từ thông báo rồi bấm Back về đây.
      case RenderDone() when identical(status, _opened):
        _isLeaving = true;
        _leave();
      case RenderDone():
        _isLeaving = true;
        context.pushReplacement(AppRoutes.player(projectId));
      case null:
        _isLeaving = true;
        _leave();
      default:
        break;
    }
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.library);

  Future<void> _stop() async {
    final l10n = AppLocalizations.of(context);
    final queue = ref.read(renderQueueProvider.notifier);
    if (ref.read(renderQueueProvider)[projectId]
        case RenderRunning(:final progress) when progress.total > 0) {
      final answer = showConfirmDialog(
        context,
        title: l10n.renderStopTitle,
        message: l10n.renderStopMessage(progress.done, progress.total),
        confirmLabel: l10n.renderStopConfirm,
        cancelLabel: l10n.renderStopCancel,
        icon: Icons.stop_circle_outlined,
        destructive: true,
      );
      _dialog = _topRoute;
      final confirmed = await answer;
      _dialog = null;
      if (!confirmed || !mounted) return;
    }
    queue.cancel(projectId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    ref.listen(
      renderQueueProvider.select((jobs) => jobs[projectId]),
      (_, _) => _follow(),
    );
    // Đúng cho cả lần vẽ đầu và lúc quay lại từ màn nằm trên.
    if (ModalRoute.isCurrentOf(context) ?? true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
    }
    final status = ref.watch(
      renderQueueProvider.select((jobs) => jobs[projectId]),
    );
    final project = ref.watch(projectProvider(projectId)).value;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _close();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppBackgrounds.of(context).orange),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            toolbarHeight: AppSize.editorToolbar,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.renderTitle),
                if (project != null)
                  Text(
                    l10n.renderSubtitle(
                      project.title,
                      project.accent.only?.label(l10n) ?? l10n.castVoicesMixed,
                      speedText(project.settings.speed),
                    ),
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.sm,
                      AppSpacing.screen,
                      AppSpacing.md,
                    ),
                    child: switch (status) {
                      RenderRunning(:final progress) => _Progress(
                        projectId: projectId,
                        progress: progress,
                      ),
                      RenderWaiting() => EmptyState(
                        icon: Icons.hourglass_empty,
                        title: l10n.renderWaitingTitle,
                        message: l10n.renderWaitingMessage,
                      ),
                      RenderFailed(:final error) => _Failure(
                        error,
                        isDialogue: project?.type == ProjectType.dialogue,
                      ),
                      RenderDone() || null => const SizedBox.shrink(),
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.xs,
                    AppSpacing.screen,
                    AppSpacing.lg,
                  ),
                  child: _buttons(l10n, status),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buttons(AppLocalizations l10n, RenderStatus? status) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.sm,
    children: switch (status) {
      RenderWaiting() || RenderRunning() => [
        AppButton(
          label: l10n.renderStop,
          icon: Icons.stop,
          variant: AppButtonVariant.dangerOutline,
          onPressed: _stop,
        ),
      ],
      RenderFailed(:final error) => [
        if (error is RenderNoVoiceException)
          AppButton(
            label: l10n.voicePackMissingAction,
            onPressed: () => unawaited(context.push(AppRoutes.voicePacks)),
          ),
        // Tag sai thì thử lại vẫn sai, phải sửa bài trước.
        if (error is! RenderTagException)
          AppButton(
            label: l10n.actionRetry,
            variant: error is RenderNoVoiceException
                ? AppButtonVariant.outline
                : AppButtonVariant.primary,
            onPressed: () =>
                ref.read(renderQueueProvider.notifier).start(projectId),
          ),
        AppButton(
          label: l10n.renderBackToEditor,
          variant: AppButtonVariant.outline,
          onPressed: _leave,
        ),
      ],
      RenderDone() || null => const [],
    },
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.projectId, required this.progress});

  final int projectId;
  final RenderProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Center(child: _Ring(progress)),
        if (progress.regenerated case final count?)
          Text(
            l10n.renderRegenerating(count),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        Text(
          switch (progress.remaining) {
            _ when progress.stage == RenderStage.preparing =>
              l10n.renderEstimating,
            null => l10n.renderEstimating,
            final left when left < const Duration(minutes: 1) =>
              l10n.renderLessThanMinuteLeft,
            final left => l10n.renderMinutesLeft((left.inSeconds / 60).round()),
          },
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (progress.text case final text?)
          _CurrentSentence(
            projectId: projectId,
            part: progress.part,
            characterId: progress.characterId,
            text: text,
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            for (final stage in RenderStage.values)
              _Stage(
                switch (stage) {
                  RenderStage.preparing => l10n.renderStagePreparing,
                  RenderStage.reading => l10n.renderStageReading,
                  RenderStage.saving => l10n.renderStageSaving,
                },
                isDone: stage.index < progress.stage.index,
                isCurrent: stage == progress.stage,
              ),
          ],
        ),
        _Hint(isIos ? l10n.renderBackgroundHintIos : l10n.renderBackgroundHint),
      ],
    );
  }
}

/// Vòng tiến độ, ở giữa là phần trăm và câu đang xử lý.
class _Ring extends StatelessWidget {
  const _Ring(this.progress);

  static const _size = 230.0;

  final RenderProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      container: true,
      label: l10n.renderPercentLabel(progress.percent),
      child: SizedBox.square(
        dimension: _size,
        child: CustomPaint(
          painter: _RingPainter(
            value: progress.percent / 100,
            background: scheme.surface,
            track: scheme.surfaceContainerHigh,
            start: scheme.primary,
            end: scheme.secondary,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        '${progress.percent}%',
                        style: theme.textTheme.displayMedium,
                      ),
                    ),
                    if (progress.total > 0)
                      Text(
                        l10n.renderSentenceCount(
                          progress.current,
                          progress.total,
                        ),
                        style: theme.textTheme.labelLarge!.copyWith(
                          color: scheme.onSurfaceVariant,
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

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.background,
    required this.track,
    required this.start,
    required this.end,
  });

  static const _stroke = 18.0;

  final double value;
  final Color background;
  final Color track;
  final Color start;
  final Color end;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - _stroke) / 2;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawCircle(center, radius, Paint()..color = background)
      ..drawCircle(center, radius, line..color = track);
    if (value <= 0) return;
    canvas.drawArc(
      bounds,
      -pi / 2,
      2 * pi * value,
      false,
      line
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [start, end],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.background != background ||
      old.track != track ||
      old.start != start ||
      old.end != end;
}

class _CurrentSentence extends ConsumerWidget {
  const _CurrentSentence({
    required this.projectId,
    required this.part,
    required this.characterId,
    required this.text,
  });

  final int projectId;
  final LessonPart part;
  final int? characterId;
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final speaker = ref
        .watch(projectCharactersProvider(projectId))
        .value
        ?.where((character) => character.id == characterId)
        .firstOrNull;
    final name =
        speaker?.name ??
        (part == LessonPart.body ? l10n.castVoicesNarrator : l10n.announcer);
    // Người đọc của đoạn văn có màu cam như ở màn soạn.
    final colorIndex = speaker?.colorIndex ?? 1;
    final radius = BorderRadius.circular(AppRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.of(context).cardBorder),
        boxShadow: AppElevation.of(context).card,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            CharacterAvatar(name: name, colorIndex: colorIndex, radius: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.renderReading(name),
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: CharacterColors.of(context)
                          .colors[colorIndex]
                          .text,
                    ),
                  ),
                  Text(
                    l10n.renderQuote(text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage(this.label, {required this.isDone, required this.isCurrent});

  final String label;
  final bool isDone;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      spacing: AppSpacing.sm,
      children: [
        Icon(
          isDone
              ? Icons.check_circle
              : isCurrent
              ? Icons.graphic_eq
              : Icons.radio_button_unchecked,
          size: 28,
          color: isDone
              ? scheme.tertiary
              : isCurrent
              ? scheme.secondary
              : scheme.onSurfaceVariant,
        ),
        Expanded(
          child: Text(
            label,
            semanticsLabel: isDone
                ? AppLocalizations.of(context).renderStageDone(label)
                : null,
            style: theme.textTheme.labelLarge!.copyWith(
              color: isDone || isCurrent ? null : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            Icon(Icons.info_outline, size: 20, color: scheme.primary),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure(this.error, {required this.isDialogue});

  final RenderException error;
  final bool isDialogue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final error = this.error;
    return Semantics(
      liveRegion: true,
      child: Column(
        spacing: AppSpacing.md,
        children: [
          EmptyState(
            icon: Icons.error_outline,
            title: l10n.renderFailedTitle,
            message: switch (error) {
              RenderSentenceException(
                :final part,
                :final number,
                :final turn,
              ) =>
                switch (part) {
                  LessonPart.intro => l10n.renderFailedIntro,
                  LessonPart.question => l10n.renderFailedQuestion,
                  LessonPart.again => l10n.renderFailedAgain,
                  _ =>
                    isDialogue
                        ? l10n.renderFailedTurnSentence(number, turn)
                        : l10n.renderFailedPassageSentence(number, turn),
                },
              RenderTagException(:final count) => l10n.renderFailedTags(count),
              RenderNothingToReadException() => l10n.ttsNothingToRead,
              RenderNoVoiceException() => l10n.renderFailedNoVoice,
              RenderNotEnoughSpaceException() => l10n.renderFailedSpace,
              RenderNotSavedException() ||
              RenderCancelledException() => l10n.renderFailedSave,
            },
          ),
          if (error is RenderSentenceException) ...[
            Text(
              l10n.renderQuote(error.text),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            Text(
              ttsErrorMessage(l10n, error.cause),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
