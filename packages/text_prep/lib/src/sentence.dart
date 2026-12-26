import 'dictionary.dart';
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
    this._known = const {},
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

  /// Các từ trong những cách đọc lấy từ từ điển phát âm, viết thường.
  final Set<String> _known;

  /// Bỏ khỏi danh sách từ lạ [words] những từ do chính giáo viên viết trong từ
  /// điển phát âm: họ đã nghe thử và chọn cách đọc đó.
  List<String> withoutKnown(List<String> words) => _known.isEmpty
      ? words
      : [
          for (final word in words)
            if (word.toLowerCase().replaceAll('’', "'") case final lower
                when !_known.contains(lower) &&
                    !_known.contains(lower.replaceFirst(_possessive, '')))
              word,
        ];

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
final _wordEnd = RegExp(r'[\p{L}\p{N}]\p{M}*$', unicode: true);
final _wordStart = RegExp(r'^[\p{L}\p{N}]', unicode: true);
final _digitEnd = RegExp(r'\p{N}\p{M}*$', unicode: true);
final _possessive = RegExp(r"'s$");
final _digitStart = RegExp(r'^\p{N}', unicode: true);

/// Có chữ nào để đọc trong [text] không: chữ hoặc số thường, hay một tag khác
/// `[pause N]`. Đúng khi và chỉ khi [readSentence] ra ít nhất một phần; mọi nút
/// nghe và nút tạo bài hỏi qua hàm này.
bool isReadable(String text) {
  var end = 0;
  for (final tag in parseTags(text)) {
    if (tag.problem != null || tag.kind != TagKind.pause) return true;
    if (_readable.hasMatch(text.substring(end, tag.start))) return true;
    end = tag.end;
  }
  return _readable.hasMatch(text.substring(end));
}

/// Đọc một câu do [splitSentences] tách ra. Câu không có tag có đúng một phần,
/// là `explain` của câu. Tag sai cú pháp được coi là chữ thường; nơi gọi phải
/// chặn trước bằng [countTagProblems].
///
/// Quy tắc nghỉ: các `[pause N]` liền nhau cộng lại và thay cho nhịp đánh vần
/// ở chỗ đó, không cộng thêm.
///
/// [dictionary] chỉ áp cho chữ thường, không áp cho chữ trong tag; cách đọc của
/// nó được điền vào sau bước chuẩn hoá.
ScriptSentence readSentence(
  String sentence, {
  TagOptions options = const TagOptions(),
  Accent accent = Accent.us,
  ReadingDictionary dictionary = ReadingDictionary.empty,
}) => _read(sentence, options, accent, explain, dictionary);

/// Như [readSentence] nhưng chữ thường không được chuẩn hoá: đúng số phần và
/// các khoảng nghỉ, nhanh hơn nhiều lần. Dùng để ước tính thời lượng.
ScriptSentence outlineSentence(
  String sentence, {
  TagOptions options = const TagOptions(),
}) => _read(
  sentence,
  options,
  Accent.us,
  (piece) => piece.trim(),
  ReadingDictionary.empty,
);

ScriptSentence _read(
  String sentence,
  TagOptions options,
  Accent accent,
  String Function(String piece) normalize,
  ReadingDictionary dictionary,
) {
  final words = DictionaryPass(dictionary, sentence);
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
    final spoken = words.reveal(normalize(piece));
    if (spoken.isNotEmpty) add(spoken);
  }

  // Bản đọc của một tag là những từ riêng: không dính vào tag bên cạnh hay vào
  // chữ thường. Chỉ `{say:}` được nối với chữ cái dính liền nó, như "{say:…}s".
  void append(String piece, {bool isGlued = false}) {
    if (piece.isEmpty) return;
    final end = isGlued ? _digitEnd : _wordEnd;
    final start = isGlued ? _digitStart : _wordStart;
    if (_wordEnd.hasMatch('$text') &&
        _wordStart.hasMatch(piece) &&
        (end.hasMatch('$text') || start.hasMatch(piece))) {
      text.write(' ');
    }
    text.write(piece);
  }

  var end = 0;
  TagKind? previous;
  for (final tag in tags) {
    final between = words.hide(sentence.substring(end, tag.start));
    append(between, isGlued: previous != TagKind.digits);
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
      case TagKind.say:
        append(tag.spoken, isGlued: previous == null || between.isNotEmpty);
    }
    previous = tag.kind;
  }
  append(
    words.hide(sentence.substring(end)),
    isGlued: previous != TagKind.digits,
  );
  flush();
  return ScriptSentence(
    text: sentence,
    display: transcriptText(sentence).trim(),
    parts: parts,
    pauseAfter: pause,
    known: words.knownWords,
  );
}
