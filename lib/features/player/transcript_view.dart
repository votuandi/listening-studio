import 'dart:async';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/character.dart';
import '../../l10n/generated/app_localizations.dart';
import '../editor/dialogue_controller.dart';
import '../library/library_labels.dart';
import 'lesson_controller.dart';

/// Các câu của bản đang nghe. Câu đang phát được tô và tự cuộn tới; bấm một câu
/// thì nghe từ câu đó.
class TranscriptView extends ConsumerStatefulWidget {
  const TranscriptView({
    required this.projectId,
    required this.timeline,
    this.header,
    super.key,
  });

  final int projectId;

  /// Của bản đang nghe, không phải nội dung mới sửa ở màn soạn.
  final Timeline timeline;
  final Widget? header;

  @override
  ConsumerState<TranscriptView> createState() => _TranscriptViewState();
}

class _TranscriptViewState extends ConsumerState<TranscriptView> {
  final _scroll = ScrollController();
  late List<GlobalKey> _rows = _keys();
  late final AppLifecycleListener _lifecycle;

  List<GlobalKey> _keys() => [
    for (final _ in widget.timeline.transcript) GlobalKey(),
  ];

  /// Dòng của câu thứ [sentence] trong `timeline.sentences`: các lần phát của một
  /// câu chung một dòng.
  int _rowOf(int sentence) =>
      widget.timeline.transcript.indexWhere((row) => row.contains(sentence));

  @override
  void initState() {
    super.initState();
    // Ở nền không vẽ khung hình nào nên việc cuộn theo đã dừng lại.
    _lifecycle = AppLifecycleListener(onShow: _showCurrent);
    _showCurrent();
  }

  @override
  void didUpdateWidget(TranscriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timeline != widget.timeline) {
      _rows = _keys();
      _showCurrent();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _showCurrent() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final sentence = ref
        .read(lessonControllerProvider(widget.projectId))
        .sentence;
    // Câu đầu thì giữ nguyên để còn thấy phần phía trên.
    if (sentence != null && _rowOf(sentence) > 0) {
      _scrollTo(sentence, Duration.zero);
    }
  });

  void _scrollTo(int sentence, Duration duration) {
    final row = _rows.elementAtOrNull(_rowOf(sentence))?.currentContext;
    if (row == null) return;
    unawaited(
      Scrollable.ensureVisible(
        row,
        alignment: 0.3,
        duration: duration,
        curve: Curves.easeInOut,
      ),
    );
  }

  /// Nghe tới câu kế tiếp thì cuộn theo, trừ khi giáo viên đang kéo hoặc đã kéo
  /// đi chỗ khác; kéo về lại câu đang nghe thì theo tiếp. Nhảy tới chỗ khác thì
  /// luôn cuộn.
  void _follow(int? last, int? next) {
    if (next == null) return;
    final sentences = widget.timeline.sentences;
    final isNextInOrder =
        last != null &&
        next > last &&
        !sentences.getRange(last + 1, next).any((s) => s.isAudible);
    if (isNextInOrder && (_isUserScrolling || !_isVisible(last))) return;
    _scrollTo(
      next,
      MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
    );
  }

  bool get _isUserScrolling =>
      _scroll.hasClients &&
      _scroll.position.userScrollDirection != ScrollDirection.idle;

  bool _isVisible(int sentence) {
    final row = _rows[_rowOf(sentence)].currentContext?.findRenderObject();
    if (row is! RenderBox || !row.attached || !_scroll.hasClients) return false;
    final viewport = RenderAbstractViewport.of(row);
    final position = _scroll.position;
    final top = viewport.getOffsetToReveal(row, 0).offset;
    return top + row.size.height > position.pixels &&
        top < position.pixels + position.viewportDimension;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    ref.listen<int?>(
      lessonControllerProvider(widget.projectId).select((s) => s.sentence),
      _follow,
    );
    final characters = {
      for (final character
          in ref.watch(projectCharactersProvider(widget.projectId)).value ??
              const <Character>[])
        character.id: character,
    };
    final Timeline(:sentences, :transcript) = widget.timeline;
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xxs,
        children: [
          ?widget.header,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: Semantics(
              header: true,
              child: Text(
                l10n.playerTranscript.toUpperCase(),
                style: theme.textTheme.labelSmall!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          for (final (i, row) in transcript.indexed)
            _SentenceRow(
              key: _rows[i],
              projectId: widget.projectId,
              sentences: [for (final index in row) (index, sentences[index])],
              speaker: _speaker(
                sentences[row.first],
                i == 0 ? null : sentences[transcript[i - 1].first],
                characters,
              ),
            ),
        ],
      ),
    );
  }

  /// Null với đoạn văn, và khi [previous] cùng lượt: lượt nhiều câu chỉ ghi tên ở
  /// câu đầu. Timeline chỉ giữ id, nên người đã bị xoá sau lúc tạo thì không còn
  /// tên.
  _Speaker? _speaker(
    TimelineSentence sentence,
    TimelineSentence? previous,
    Map<int, Character> characters,
  ) {
    final isAnnouncement = sentence.part != LessonPart.body;
    if (previous != null &&
        isAnnouncement == (previous.part != LessonPart.body) &&
        previous.segmentId == sentence.segmentId) {
      return null;
    }
    if (isAnnouncement) {
      return (
        name: AppLocalizations.of(context).announcer,
        color: AppColors.of(context).onAudioStale,
      );
    }
    final id = sentence.characterId;
    if (id == null) return null;
    final character = characters[id];
    if (character == null) {
      return (
        name: AppLocalizations.of(context).playerDeletedSpeaker,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      );
    }
    return (
      name: character.name,
      color: CharacterColors.of(context).colors[character.colorIndex].text,
    );
  }
}

typedef _Speaker = ({String name, Color color});

class _SentenceRow extends ConsumerWidget {
  const _SentenceRow({
    required this.projectId,
    required this.sentences,
    required this.speaker,
    super.key,
  });

  final int projectId;

  /// Câu này ở từng lần phát, kèm vị trí trong `timeline.sentences`.
  final List<(int, TimelineSentence)> sentences;
  final _Speaker? speaker;

  /// Lần đang nghe, để bấm thì nghe lại trong chính lần đó. Câu không có ở lần
  /// đó thì lấy lần gần nhất phía trước, rồi tới lần đầu.
  TimelineSentence _heardAt(int? play) => sentences
      .map((s) => s.$2)
      .lastWhere(
        (sentence) => sentence.play <= (play ?? 1),
        orElse: () => sentences.first.$2,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = lessonControllerProvider(projectId);
    final isCurrent = ref.watch(
      provider.select((s) => sentences.any((other) => other.$1 == s.sentence)),
    );
    final sentence = _heardAt(ref.watch(provider.select((s) => s.play)));
    final speaker = this.speaker;
    return Semantics(
      selected: isCurrent,
      child: Material(
        color: isCurrent ? scheme.primaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(
            color: isCurrent ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // Câu chỉ có dấu câu không có tiếng nên không có chỗ để nhảy tới.
          onTap: sentence.isAudible
              ? () => ref.read(provider.notifier).seek(sentence.seekPosition)
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: AppSpacing.sm,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: MediaQuery.textScalerOf(context)
                          .scale(AppSize.transcriptTime),
                    ),
                    child: Text(
                      minutesSeconds(sentence.start),
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (speaker != null)
                            TextSpan(
                              text: l10n.playerSpeaker(speaker.name),
                              style: theme.textTheme.titleMedium!.copyWith(
                                color: speaker.color,
                              ),
                            ),
                          TextSpan(text: sentence.text),
                        ],
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
