import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../../app/theme/app_dimensions.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';

/// Các câu đã tách, đánh số liên tục cả bài và nhóm theo đoạn. Câu có số, giờ,
/// viết tắt thì kèm cách đọc.
class SentencePreviewScreen extends StatelessWidget {
  SentencePreviewScreen(Passage passage, {super.key})
    : _rows = _toRows(passage);

  final List<_Row> _rows;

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
    return Scaffold(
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
          return MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: AppSpacing.sm,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: AppSpacing.xl),
                    child: Text(
                      '${row.number}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelMedium!.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Expanded(child: _Sentence(row.sentence)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Sentence extends StatelessWidget {
  const _Sentence(this.sentence);

  final String sentence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(sentence, style: theme.textTheme.bodyLarge);
    // Chỉ câu đang hiện mới được chuẩn hoá, nên bài dài vẫn mở ngay.
    final spoken = explain(sentence);
    if (_letters(spoken) == _letters(sentence)) return text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        text,
        Text(
          AppLocalizations.of(context).sentencePreviewSpoken(spoken),
          style: theme.textTheme.bodySmall!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// Đổi kiểu dấu nháy hay gạch ngang không làm khác cách đọc.
  static String _letters(String text) => text.replaceAll(_notLetters, '');
  static final _notLetters = RegExp(r'[^\p{L}\p{N}\p{S}]', unicode: true);
}

/// Tiêu đề đoạn khi [paragraph] khác null, còn lại là một câu.
typedef _Row = ({int? paragraph, int number, String sentence});
