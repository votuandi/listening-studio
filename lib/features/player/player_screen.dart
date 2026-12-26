import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/audio/lesson_player.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';
import '../../ui/warning_box.dart';
import '../editor/project_voices.dart';
import '../library/library_labels.dart';
import 'lesson_controller.dart';

/// Nghe bài vừa tạo và xem những từ cần nghe lại. Bản tối thiểu; US-25 thay
/// bằng trình phát đầy đủ ở cùng đường dẫn.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen(this.projectId, {super.key});

  final int projectId;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(ref.read(lessonPlayerProvider).pause()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _play(LessonPlayer player, String path) async {
    try {
      await player.play(path);
    } on Exception {
      if (!mounted) return;
      showAppToast(context, AppLocalizations.of(context).playerFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final project = ref.watch(projectProvider(widget.projectId)).value;
    final lesson = ref.watch(lessonProvider(widget.projectId));
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppBackgrounds.of(context).green),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(l10n.playerTitle),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: switch (lesson) {
              AsyncData(value: final lesson?) => _lesson(
                l10n,
                project?.title ?? '',
                lesson,
              ),
              AsyncData() || AsyncError() => Center(
                child: EmptyState(
                  icon: Icons.graphic_eq,
                  title: l10n.playerMissingTitle,
                  message: l10n.playerMissingMessage,
                ),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ),
      ),
    );
  }

  Widget _lesson(AppLocalizations l10n, String title, Lesson lesson) {
    final theme = Theme.of(context);
    final (:wavPath, :timeline) = lesson;
    final player = ref.watch(lessonPlayerProvider);
    final unknown = [
      for (final (i, sentence) in timeline.sentences.indexed)
        if (sentence.unknownWords.isNotEmpty)
          l10n.playerUnknownSentence(i + 1, sentence.unknownWords.join(', ')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Text(title, style: theme.textTheme.headlineSmall),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            l10n.playerDuration(minutesSeconds(timeline.duration)),
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        StreamBuilder(
          stream: player.playing,
          initialData: false,
          builder: (_, playing) => playing.data!
              ? AppButton(
                  label: l10n.playerPause,
                  icon: Icons.pause,
                  onPressed: player.pause,
                )
              : AppButton(
                  label: l10n.playerPlay,
                  icon: Icons.play_arrow,
                  onPressed: () => _play(player, wavPath),
                ),
        ),
        if (unknown.isNotEmpty)
          WarningBox([l10n.playerUnknownWords, ...unknown].join('\n')),
      ],
    );
  }
}
