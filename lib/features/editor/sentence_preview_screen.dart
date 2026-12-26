import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../../app/theme/app_dimensions.dart';
import '../../data/providers.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/tag_text.dart';
import '../voices/voice_preview.dart';
import '../voices/voice_tile.dart';
import 'project_voices.dart';

/// Các câu đã tách, đánh số liên tục cả bài và nhóm theo đoạn. Câu có số, giờ,
/// viết tắt thì kèm cách đọc. Mỗi câu có nút nghe bằng giọng của người đọc.
class SentencePreviewScreen extends ConsumerStatefulWidget {
  const SentencePreviewScreen(this.projectId, this.passage, {super.key});

  final int projectId;
  final Passage passage;

  @override
  ConsumerState<SentencePreviewScreen> createState() =>
      _SentencePreviewScreenState();
}

class _SentencePreviewScreenState extends ConsumerState<SentencePreviewScreen>
    with VoicePreviewing, TextPreviewing {
  late final List<_Row> _rows = _toRows(widget.passage);

  @override
  void showPreviewMessage(String message) => showAppToast(context, message);

  static List<_Row> _toRows(Passage passage) {
    final rows = <_Row>[];
    var number = 0;
    for (final (i, sentences) in passage.paragraphs.indexed) {
      rows.add((paragraph: i + 1, number: 0, sentence: ''));
      for (final sentence in sentences) {
        rows.add((paragraph: null, number: ++number, sentence: sentence));
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final voices = ref.watch(projectVoicesProvider(widget.projectId)).value;
    final reader = voices?.readers.firstOrNull;
    final tags = voices?.tuning.settings.tags ?? const TagOptions();
    final dictionary = ref.watch(_dictionaryProvider);
    PreviewText previewOf(_Row row) => (
      id: row.number,
      text: row.sentence,
      voiceId: reader?.spoken?.id,
      speed: reader?.speed ?? normalSpeed,
      tags: tags,
    );
    watchTextPreview(_rows.map(previewOf));
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) stopTextPreview();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.sentencePreviewTitle)),
        body: ListView.builder(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            MediaQuery.paddingOf(context).bottom + AppSpacing.lg,
          ),
          itemCount: _rows.length,
          itemBuilder: (context, index) {
            final row = _rows[index];
            if (row.paragraph case final paragraph?) {
              return Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.lg,
                  bottom: AppSpacing.xxs,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.sentencePreviewParagraph(paragraph),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              );
            }
            return Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: AppSpacing.sm,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: AppSpacing.xl,
                            ),
                            child: Text(
                              '${row.number}',
                              textAlign: TextAlign.end,
                              style: theme.textTheme.labelMedium!.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _Sentence(
                              row.sentence,
                              tags: tags,
                              accent: reader?.spoken?.accent ?? Accent.us,
                              dictionary: dictionary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (isReadable(row.sentence))
                  Consumer(
                    builder: (_, ref, _) => TextPreviewButton(
                      playback: watchPlayback(ref, previewOf(row)),
                      playLabel: l10n.previewPlaySentence(row.number),
                      stopLabel: l10n.previewStopSentence(row.number),
                      onPressed: () => toggleTextPreview(previewOf(row)),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

final _dictionaryProvider = Provider.autoDispose(
  (ref) =>
      ReadingDictionary(ref.watch(dictionaryRulesProvider).value ?? const []),
);

class _Sentence extends StatelessWidget {
  const _Sentence(
    this.sentence, {
    required this.tags,
    required this.accent,
    required this.dictionary,
  });

  final String sentence;
  final TagOptions tags;
  final Accent accent;
  final ReadingDictionary dictionary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final text = Text.rich(
      tagTextSpan(context, sentence),
      style: theme.textTheme.bodyLarge,
    );
    final problem = parseTags(sentence)
        .where((tag) => tag.problem != null)
        .firstOrNull;
    // Chỉ câu đang hiện mới được chuẩn hoá, nên bài dài vẫn mở ngay.
    final note = problem == null
        ? _spoken(l10n)
        : tagProblemMessage(l10n, problem);
    if (note == null) return text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        text,
        Text(
          note,
          style: theme.textTheme.bodySmall!.copyWith(
            color: problem == null
                ? theme.colorScheme.onSurfaceVariant
                : theme.colorScheme.error,
          ),
        ),
      ],
    );
  }

  /// Null khi câu đọc đúng như viết.
  String? _spoken(AppLocalizations l10n) {
    final spoken = readSentence(
      sentence,
      options: tags,
      accent: accent,
      dictionary: dictionary,
    ).spokenText;
    return _letters(spoken) == _letters(sentence)
        ? null
        : l10n.sentencePreviewSpoken(spoken);
  }

  /// Đổi kiểu dấu nháy hay gạch ngang không làm khác cách đọc.
  static String _letters(String text) => text.replaceAll(_notLetters, '');
  static final _notLetters = RegExp(r'[^\p{L}\p{N}\p{S}]', unicode: true);
}

/// Tiêu đề đoạn khi [paragraph] khác null, còn lại là một câu.
typedef _Row = ({int? paragraph, int number, String sentence});
