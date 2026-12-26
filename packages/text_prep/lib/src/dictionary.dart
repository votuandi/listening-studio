import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'fold.dart';
import 'normalize.dart';
import 'sentence.dart';
import 'split.dart';
import 'tags.dart';

/// Một mục của từ điển phát âm: chữ [word] trong bài được đọc thành [reading].
typedef ReadingRule = ({String word, String reading, bool matchCase});

/// Từ điển phát âm của giáo viên. Khớp trên chữ gốc theo nguyên từ, ở mỗi chỗ
/// lấy mục dài nhất, quét đúng một lượt nên cách đọc không bị thay tiếp.
///
/// Hai mục trùng nhau (xem [sameWord]) thì mục đứng trước thắng; mục hỏng bị bỏ.
class ReadingDictionary {
  factory ReadingDictionary(Iterable<ReadingRule> rules) =>
      ReadingDictionary._of([
        for (final rule in rules)
          if (isDictionaryText(rule.word) && isDictionaryText(rule.reading))
            _Entry(rule),
      ]);

  factory ReadingDictionary._of(List<_Entry> entries) {
    final groups = <String, List<_Entry>>{};
    for (final entry in entries) {
      (groups[entry.tokens.first.lower] ??= []).add(entry);
    }
    for (final group in groups.values) {
      if (group.length < 2) continue;
      // Các mục dài bằng nhau phải giữ thứ tự.
      final order = {for (final (i, entry) in group.indexed) entry: i};
      group.sort((a, b) {
        final byLength = b.tokens.length.compareTo(a.tokens.length);
        return byLength != 0 ? byLength : order[a]!.compareTo(order[b]!);
      });
    }
    return ReadingDictionary._(entries, groups);
  }

  const ReadingDictionary._(this._entries, this._groups);

  static const empty = ReadingDictionary._([], {});

  final List<_Entry> _entries;

  /// Theo từ đầu tiên viết thường; mục dài đứng trước.
  final Map<String, List<_Entry>> _groups;

  bool get isEmpty => _entries.isEmpty;
  List<ReadingRule> get rules => [for (final entry in _entries) entry.rule];

  /// Các chỗ khớp trong [text], theo thứ tự. [text] phải ở dạng NFC và không có
  /// tag.
  List<({int start, int end, _Entry entry})> _find(String text) {
    if (isEmpty) return const [];
    final tokens = _scan(text);
    final found = <({int start, int end, _Entry entry})>[];
    var i = 0;
    while (i < tokens.length) {
      final entry = _entryAt(tokens, i);
      if (entry == null) {
        i++;
        continue;
      }
      final last = i + entry.tokens.length - 1;
      found.add((start: tokens[i].start, end: tokens[last].end, entry: entry));
      i = last + 1;
    }
    return found;
  }

  _Entry? _entryAt(List<_Token> tokens, int start) {
    final group = _groups[tokens[start].lower];
    if (group == null || !_canStart(tokens, start)) return null;
    for (final entry in group) {
      if (entry.matches(tokens, start) &&
          _canEnd(tokens, start + entry.tokens.length - 1)) {
        return entry;
      }
    }
    return null;
  }

  /// Các mục được dùng khi đọc [texts], đủ để đọc lại y như cả từ điển.
  ReadingDictionary usedIn(Iterable<String> texts) {
    if (isEmpty) return this;
    final used = {
      for (final text in texts)
        for (final sentence in splitSentences(text))
          for (final piece in _plainPieces(sentence))
            for (final match in _find(piece)) match.entry,
    };
    return ReadingDictionary._of([..._entries.where(used.contains)]);
  }
}

/// Chỗ khác nhau giữa hai từ điển, để biết câu nào nghe khác đi.
class DictionaryDifference {
  DictionaryDifference(this._a, this._b);

  final ReadingDictionary _a;
  final ReadingDictionary _b;

  /// Các mục chỉ có ở một bên. Chữ không có mục nào trong này thì hai bên đọc
  /// như nhau, nên hầu hết bài được bỏ qua sau một lượt quét.
  late final ReadingDictionary _changed = () {
    if (identical(_a, _b)) return ReadingDictionary.empty;
    final a = _a.rules.toSet();
    final b = _b.rules.toSet();
    return ReadingDictionary._of([
      ..._a._entries.where((entry) => !b.contains(entry.rule)),
      ..._b._entries.where((entry) => !a.contains(entry.rule)),
    ]);
  }();

  bool get isEmpty => _changed.isEmpty;

  /// Có câu nào của [text] nghe khác đi không, tức bản đọc đưa vào TTS khác
  /// nhau. Mục "Mr. → Mister" thì không, vì vốn đã đọc như vậy.
  bool affects(String text) =>
      !isEmpty &&
      _plainPieces(text).any((piece) => _changed._find(piece).isNotEmpty) &&
      splitSentences(text).any(_isDifferent);

  bool _isDifferent(String sentence) {
    if (!_plainPieces(sentence).any((p) => _changed._find(p).isNotEmpty)) {
      return false;
    }
    final a = readSentence(sentence, dictionary: _a).parts;
    final b = readSentence(sentence, dictionary: _b).parts;
    return a.length != b.length ||
        a.indexed.any((part) => part.$2 != b[part.$1]);
  }
}

/// Thay từ trong một câu bằng ký hiệu trước khi chuẩn hoá, rồi điền cách đọc
/// vào sau. Nhờ vậy từ mà bước chuẩn hoá sẽ đổi ("A4", "Mr.") vẫn khớp, còn cách
/// đọc thì không bị đổi hay bị khớp lần nữa.
class DictionaryPass {
  DictionaryPass(this._dictionary, String sentence) {
    if (_dictionary.isEmpty) return;
    // Ký hiệu phải không có trong chữ giáo viên gõ.
    final lower = sentence.toLowerCase();
    while (lower.contains(_mark)) {
      _mark += 'x';
    }
  }

  final ReadingDictionary _dictionary;
  var _mark = 'zqx';
  final _spoken = <String>[];

  /// Các từ của những cách đọc đã dùng, viết thường. Từ không có chữ Latinh thì
  /// model bỏ qua chứ không đoán, nên vẫn phải báo.
  Set<String> get knownWords => {
    for (final reading in _spoken)
      for (final match in _soundWords.allMatches(reading))
        if (match[0]!.toLowerCase() case final word
            when _latin.hasMatch(foldMarks(word)))
          foldQuotes(word),
  };

  /// [text] là một đoạn chữ thường giữa hai tag.
  String hide(String text) {
    if (_dictionary.isEmpty) return text;
    final composed = _compose(text);
    final matches = _dictionary._find(composed);
    if (matches.isEmpty) return text;
    final out = StringBuffer();
    var end = 0;
    for (final match in matches) {
      final word = composed.substring(match.start, match.end);
      out
        ..write(composed.substring(end, match.start))
        // Bước chuẩn hoá xem chữ hoa ở đầu từ, như "Dr" trước tên người.
        ..write(
          word.startsWith(_lowercase) ? _mark : _mark.replaceFirst('z', 'Z'),
        )
        ..write(_letters(_spoken.length))
        ..write('qz');
      _spoken.add(match.entry.spoken);
      end = match.end;
      // Dấu chấm của "p.m." cuối câu cũng là dấu hết câu.
      if (word.endsWith('.') &&
          _sentenceEnd.matchAsPrefix(composed, end) != null) {
        out.write('.');
      }
    }
    out.write(composed.substring(end));
    return '$out';
  }

  /// Điền cách đọc vào bản đã chuẩn hoá.
  String reveal(String text) => _spoken.isEmpty
      ? text
      : text.replaceAllMapped(
          RegExp('[Zz]${_mark.substring(1)}([a-j]+)qz'),
          (m) => _spoken[_index(m[1]!)],
        );

  /// Số viết bằng chữ, để không quy tắc nào về số đụng tới.
  static String _letters(int index) => String.fromCharCodes([
    for (final digit in '$index'.codeUnits) digit - 0x30 + 0x61,
  ]);

  static int _index(String letters) => int.parse(
    String.fromCharCodes([
      for (final letter in letters.codeUnits) letter - 0x61 + 0x30,
    ]),
  );
}

/// Dạng để lưu: NFC, không có khoảng trắng thừa.
String tidyDictionaryText(String text) =>
    _compose(text).trim().replaceAll(_spaces, ' ');

/// Dùng được làm từ gốc hay cách đọc: có chữ hoặc số, và không chứa ngoặc của
/// tag.
bool isDictionaryText(String text) =>
    _soundWords.hasMatch(foldQuotes(text)) && !_brackets.hasMatch(text);

/// Dạng để so hai từ gốc khi không phân biệt hoa thường.
String dictionaryKey(String word) => _foldWord(word).toLowerCase();

String _foldWord(String word) => foldQuotes(tidyDictionaryText(word));

/// Mọi kiểu dấu nháy đơn thành `'`. Mỗi ký tự đổi thành đúng một ký tự, nên vị
/// trí trong chữ không đổi.
String foldQuotes(String text) => text.replaceAll(_quotes, "'");

/// Hai mục tranh nhau cùng một chữ trong bài. "US" và "us" chỉ là hai mục khác
/// nhau khi cả hai đều phân biệt hoa thường.
bool sameWord(ReadingRule a, ReadingRule b) => a.matchCase && b.matchCase
    ? _foldWord(a.word) == _foldWord(b.word)
    : dictionaryKey(a.word) == dictionaryKey(b.word);

class _Entry {
  _Entry(this.rule);

  final ReadingRule rule;
  late final List<_Token> tokens = _scan(rule.word);

  /// Cách đọc đã chuẩn hoá.
  late final String spoken = explain(rule.reading);

  bool matches(List<_Token> text, int start) {
    if (start + tokens.length > text.length) return false;
    for (final (i, token) in tokens.indexed) {
      final other = text[start + i];
      if (token.lower != other.lower) return false;
      if (rule.matchCase && token.text != other.text) return false;
      if (i > 0 && token.isAttached != other.isAttached) return false;
    }
    return true;
  }
}

/// Một từ, hoặc một ký tự khác không phải khoảng trắng. [isAttached] là dính
/// liền với cái đứng trước.
class _Token {
  _Token(this.text, this.start, {required this.isAttached})
    : lower = text.toLowerCase();

  final String text;
  final String lower;
  final int start;
  final bool isAttached;

  int get end => start + text.length;
  late final bool isWord = _soundWords.hasMatch(text);
  bool get startsWithDigit => _digit.matchAsPrefix(text) != null;
  bool get endsWithDigit =>
      text.isNotEmpty && _digit.hasMatch(text[text.length - 1]);
}

List<_Token> _scan(String text) {
  // Unicode xếp "ʼ" vào chữ cái, nên phải đổi trước khi tách từ.
  final folded = foldQuotes(_compose(text));
  final tokens = <_Token>[];
  for (final match in _tokenPattern.allMatches(folded)) {
    tokens.add(
      _Token(
        match[0]!,
        match.start,
        isAttached: tokens.isNotEmpty && tokens.last.end == match.start,
      ),
    );
  }
  return tokens;
}

/// Không bắt đầu ở giữa "don't", "O'Brien" hay "3.50".
bool _canStart(List<_Token> tokens, int i) {
  if (i < 2 || !tokens[i].isWord || !tokens[i].isAttached) return true;
  final joint = tokens[i - 1];
  final before = tokens[i - 2];
  if (!joint.isAttached || !before.isWord) return true;
  if (joint.text == "'") return false;
  return !(_digitJoints.contains(joint.text) &&
      tokens[i].startsWithDigit &&
      before.endsWithDigit);
}

/// Như [_canStart], nhưng cho "'s" đứng sau: "Nguyen's" vẫn là Nguyen.
bool _canEnd(List<_Token> tokens, int i) {
  if (i + 2 >= tokens.length || !tokens[i].isWord) return true;
  final joint = tokens[i + 1];
  final after = tokens[i + 2];
  if (!joint.isAttached || !after.isAttached || !after.isWord) return true;
  if (joint.text == "'") return after.lower == 's';
  return !(_digitJoints.contains(joint.text) &&
      tokens[i].endsWithDigit &&
      after.startsWithDigit);
}

/// Chữ thường của [sentence], không có tag.
Iterable<String> _plainPieces(String sentence) sync* {
  var end = 0;
  for (final tag in parseTags(sentence)) {
    if (tag.problem != null) continue;
    yield _compose(sentence.substring(end, tag.start));
    end = tag.end;
  }
  yield _compose(sentence.substring(end));
}

String _compose(String text) =>
    _notAscii.hasMatch(text) ? unorm.nfc(text) : text;

const _digitJoints = {'.', ',', ':', '/'};
final _notAscii = RegExp(r'[^\x00-\x7F]');
final _spaces = RegExp(r'\s+');
final _quotes = RegExp('[’‘ʼ＇]');
final _digit = RegExp(r'\p{N}', unicode: true);
final _lowercase = RegExp(r'\p{Ll}', unicode: true);
final _latin = RegExp(r"^[a-z'’]+$");
final _brackets = RegExp(r'[\[\]{}]');
final _sentenceEnd = RegExp(r'''["'”’)\]\s]*$''');
final _tokenPattern = RegExp(
  r'[\p{L}\p{N}][\p{L}\p{M}\p{N}]*|\S',
  unicode: true,
);

/// Từ như `G2p` tách ra, để so với danh sách từ lạ của nó.
final _soundWords = RegExp(
  r"[\p{L}\p{N}][\p{L}\p{M}\p{N}]*(?:['’][\p{L}\p{M}]+)*",
  unicode: true,
);
