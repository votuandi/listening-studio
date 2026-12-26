import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../app/theme/app_theme_extensions.dart';
import '../l10n/generated/app_localizations.dart';

/// Chữ của bài với tag được tô màu, tag sai được gạch chân đỏ. Ghép các mảnh lại
/// đúng bằng [text]. [composing] là phần bàn phím đang soạn, được gạch chân như
/// ô nhập thường.
TextSpan tagTextSpan(
  BuildContext context,
  String text, {
  TextStyle? style,
  TextRange composing = TextRange.empty,
}) {
  final tags = parseTags(text);
  final isComposing =
      composing.isValid &&
      !composing.isCollapsed &&
      composing.end <= text.length;
  if (tags.isEmpty && !isComposing) return TextSpan(style: style, text: text);
  final edges = <int>{
    0,
    text.length,
    for (final tag in tags) ...[tag.start, tag.end],
    if (isComposing) ...[composing.start, composing.end],
  }.toList()..sort();
  final children = <TextSpan>[];
  var next = 0;
  for (var i = 0; i + 1 < edges.length; i++) {
    final (start, end) = (edges[i], edges[i + 1]);
    while (next < tags.length && tags[next].end <= start) {
      next++;
    }
    final tag = next < tags.length && tags[next].start <= start
        ? tags[next]
        : null;
    var tagStyle = tag == null ? null : _tagStyle(context, tag);
    if (isComposing && start >= composing.start && end <= composing.end) {
      tagStyle = const TextStyle(decoration: TextDecoration.underline)
          .merge(tagStyle);
    }
    children.add(TextSpan(text: text.substring(start, end), style: tagStyle));
  }
  return TextSpan(style: style, children: children);
}

TextStyle _tagStyle(BuildContext context, InlineTag tag) {
  final scheme = Theme.of(context).colorScheme;
  if (tag.problem != null) {
    return TextStyle(
      color: scheme.error,
      decoration: TextDecoration.underline,
      decorationColor: scheme.error,
      decorationThickness: 2,
    );
  }
  final (background, color) = tagColors(context, tag.kind);
  return TextStyle(
    backgroundColor: background,
    color: color,
    fontWeight: FontWeight.w700,
  );
}

/// Màu nền và màu chữ của tag trong bài.
(Color, Color) tagColors(BuildContext context, TagKind kind) {
  final scheme = Theme.of(context).colorScheme;
  final colors = AppColors.of(context);
  return switch (kind) {
    TagKind.pause => (colors.audioStale, colors.onAudioStale),
    TagKind.spell => (scheme.primaryContainer, scheme.onPrimaryContainer),
    TagKind.digits => (colors.audioReady, colors.onAudioReady),
    TagKind.say => (colors.warning, colors.onWarning),
  };
}

const spellExample = '{spell:SMITH}';
const digitsExample = '{digits:0912 345}';
const sayExample = '{say:read|red}';

/// Tag sai ở đâu và viết thế nào cho đúng.
String tagProblemMessage(AppLocalizations l10n, InlineTag tag) =>
    switch (tag.problem!) {
      TagProblem.unclosed =>
        tag.kind == TagKind.pause
            ? l10n.tagProblemUnclosedPause
            : l10n.tagProblemUnclosed('}'),
      TagProblem.nested => l10n.tagProblemNested,
      TagProblem.missingColon => l10n.tagProblemColon('{${tag.kind.name}:…}'),
      TagProblem.empty => l10n.tagProblemEmpty,
      TagProblem.tooLong => l10n.tagProblemTooLong(maxTagLength),
      TagProblem.pauseSeconds => l10n.tagProblemPauseSeconds,
      TagProblem.pauseTotal => l10n.tagProblemPauseTotal(
        maxSentencePause.inSeconds,
      ),
      TagProblem.pauseRange => l10n.tagProblemPauseRange(maxTagPause.inSeconds),
      TagProblem.spellLetters => l10n.tagProblemSpell,
      TagProblem.digitsOnly => l10n.tagProblemDigits,
      TagProblem.sayBar => l10n.tagProblemSay(sayExample),
    };
