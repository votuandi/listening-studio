import 'g2p.dart' show Accent;
import 'normalize.dart';
import 'split.dart';
import 'tags.dart';

/// Một đoạn đọc liền hơi. [text] là bản đọc đưa thẳng vào TTS; [before] là
/// khoảng lặng trước nó: do tag, hoặc nhịp đánh vần. Ở phần đầu tiên của câu,
/// [before] chỉ có khi giáo viên đặt `[pause N]` trước câu.
typedef SpokenPart = ({Duration before, String text});

/// Một câu đã tách tag và chuẩn hoá để đọc.
class ScriptSentence {
  const ScriptSentence({
    required this.text,
    required this.display,
    required this.parts,
    this.pauseAfter = Duration.zero,
  });

  /// Chữ gốc, còn nguyên tag.
  final String text;

  /// Chữ dễ đọc cho transcript, xem [transcriptText]. Rỗng khi câu chỉ có
  /// `[pause N]`.
  final String display;

  /// Rỗng khi câu không có gì để đọc.
  final List<SpokenPart> parts;

  /// Tổng `[pause N]` ở cuối câu.
  final Duration pauseAfter;

  /// Chỉ có `[pause N]`, nên không phải là một câu.
  bool get isPause => parts.isEmpty && display.isEmpty;

  /// Bản đọc viết trong một dòng, để hiện cho giáo viên.
  String get spokenText {
    final out = StringBuffer();
    for (final (i, part) in parts.indexed) {
      if (i > 0) out.write(part.before > spellGap * 2 ? '... ' : ', ');
      out.write(
        i < parts.length - 1 && part.text.endsWith('.')
            ? part.text.substring(0, part.text.length - 1)
            : part.text,
      );
    }
    return '$out';
  }
}

final _readable = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _wordEnd = RegExp(r'[\p{L}\p{N}]$', unicode: true);
final _wordStart = RegExp(r'^[\p{L}\p{N}]', unicode: true);

/// Đọc một câu do [splitSentences] tách ra. Câu không có tag có đúng một phần,
/// là `explain` của câu. Tag sai cú pháp được coi là chữ thường; nơi gọi phải
/// chặn trước bằng [countTagProblems].
///
/// Quy tắc nghỉ: các `[pause N]` liền nhau cộng lại và thay cho nhịp đánh vần
/// ở chỗ đó, không cộng thêm.
ScriptSentence readSentence(
  String sentence, {
  TagOptions options = const TagOptions(),
  Accent accent = Accent.us,
}) {
  final tags = [
    for (final tag in parseTags(sentence))
      if (tag.problem == null) tag,
  ];
  final parts = <SpokenPart>[];
  final text = StringBuffer();
  var pause = Duration.zero;
  var gap = Duration.zero;

  void add(String spoken, [Duration minimum = Duration.zero]) {
    final before = pause > Duration.zero
        ? pause
        : parts.isEmpty
        ? Duration.zero
        : gap > minimum
        ? gap
        : minimum;
    parts.add((before: before, text: spoken));
    pause = gap = Duration.zero;
  }

  void flush() {
    final piece = '$text';
    text.clear();
    if (!_readable.hasMatch(piece)) return;
    final spoken = explain(piece);
    if (spoken.isNotEmpty) add(spoken);
  }

  void append(String piece) {
    // Chữ của tag dính liền chữ bên cạnh thì vẫn là hai từ.
    if (_wordEnd.hasMatch('$text') && _wordStart.hasMatch(piece)) {
      text.write(' ');
    }
    text.write(piece);
  }

  var end = 0;
  var afterDigits = false;
  for (final tag in tags) {
    final before = sentence.substring(end, tag.start);
    afterDigits ? append(before) : text.write(before);
    afterDigits = false;
    end = tag.end;
    switch (tag.kind) {
      case TagKind.pause:
        flush();
        pause += tag.pause;
      case TagKind.spell:
        flush();
        gap = spellGap;
        for (final unit in tag.spelling(options, accent)) {
          add(unit.text, unit.gap);
        }
        gap = spellGap;
      case TagKind.digits:
        append(tag.digitWords(options));
        afterDigits = true;
      case TagKind.say:
        text.write(tag.spoken);
    }
  }
  final rest = sentence.substring(end);
  afterDigits ? append(rest) : text.write(rest);
  flush();
  return ScriptSentence(
    text: sentence,
    display: transcriptText(sentence).trim(),
    parts: parts,
    pauseAfter: pause,
  );
}
