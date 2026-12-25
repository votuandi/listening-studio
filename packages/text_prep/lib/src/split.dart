/// Tách [text] thành các đoạn cách nhau bởi dòng trống. Khoảng trắng ngăn cách
/// nằm ở cuối đoạn trước, nên ghép các đoạn lại ra đúng [text].
List<String> splitParagraphs(String text) {
  final paragraphs = <String>[];
  var start = 0;
  for (final gap in _blankLines.allMatches(text)) {
    if (gap.end == text.length) break;
    // Dòng trống ở đầu văn bản thuộc về đoạn đầu tiên.
    if (text.substring(start, gap.start).trim().isEmpty) continue;
    paragraphs.add(text.substring(start, gap.end));
    start = gap.end;
  }
  if (start < text.length) paragraphs.add(text.substring(start));
  return paragraphs;
}

/// Tách một đoạn thành các câu, giữ nguyên chữ và bỏ khoảng trắng hai đầu câu.
/// Dấu câu và ký hiệu đứng riêng nằm chung với câu bên cạnh.
List<String> splitSentences(String paragraph) {
  final ends = <int>[];
  var start = 0;
  var hasWord = false;
  var i = 0;
  while (i < paragraph.length) {
    final code = paragraph.codeUnitAt(i);
    var end = i + 1;
    if (code == _newline) {
      while (end < paragraph.length && _isSpace(paragraph.codeUnitAt(end))) {
        end++;
      }
      if (hasWord && _breaksAtNewline(paragraph, i)) {
        ends.add(start = end);
        hasWord = false;
      }
    } else if (_terminators.contains(code)) {
      end = _skip(paragraph, end, _terminators);
      final marksEnd = end;
      end = _skip(paragraph, end, _closers);
      if (hasWord && _isSentenceEnd(paragraph, start, i, marksEnd, end)) {
        ends.add(start = end);
        hasWord = false;
      }
    } else if (!hasWord) {
      hasWord = _isWordCharacter(code);
    }
    i = end;
  }
  // Phần còn lại không có chữ nào thì thuộc về câu cuối.
  if (!hasWord && ends.isNotEmpty) ends.removeLast();
  ends.add(paragraph.length);

  final sentences = <String>[];
  start = 0;
  for (final end in ends) {
    final sentence = paragraph.substring(start, end).trim();
    if (sentence.isNotEmpty) sentences.add(sentence);
    start = end;
  }
  return sentences;
}

final _blankLines = RegExp(r'\n[^\S\n]*\n\s*');
final _space = RegExp(r'\s');

const _newline = 0x0A;
const _comma = 0x2C;
final _terminators = '.!?…'.codeUnits.toSet();
final _closers = '"\'”’)]»'.codeUnits.toSet();
final _openers = '"\'“‘([«'.codeUnits.toSet();

/// Viết tắt luôn có chữ theo sau.
const _leadingAbbreviations = {
  'mr', 'mrs', 'ms', 'dr', 'prof', 'rev', 'st', 'mt', 'capt', 'gen', //
  'vs', 'cf', 'e.g', 'i.e',
};

/// Viết tắt chỉ khi có số theo sau, còn lại là một từ hay một câu ("No.").
const _numberAbbreviations = {'no', 'nos', 'p', 'pp', 'vol', 'fig', 'ch'};

/// Viết tắt có thể đứng cuối câu: hết câu khi chữ sau viết hoa.
const _otherAbbreviations = {
  'etc', 'inc', 'ltd', 'co', 'corp', 'jr', 'sr', 'approx', 'dept', 'ave', //
  'rd', 'jan', 'feb', 'aug', 'sept', 'oct', 'nov', 'dec',
};
final _dottedAbbreviation = RegExp(r'^(\p{L}\.)+\p{L}$', unicode: true);
final _listNumber = RegExp(r'^\d+$');
final _initial = RegExp(r'^\p{L}$', unicode: true);

/// Dấu câu nằm ở [mark]..[marksEnd], ngoặc đóng ngay sau nó tới [end].
bool _isSentenceEnd(String text, int start, int mark, int marksEnd, int end) {
  if (end < text.length && !_isSpace(text.codeUnitAt(end))) return false;
  final next = _nextCharacter(text, end);
  // Hết đoạn: vòng lặp chính tự đóng câu cuối.
  if (next == null) return false;
  final quoted = end > marksEnd;
  final isPeriod = marksEnd == mark + 1 && text[mark] == '.';
  if (!isPeriod) {
    final isEllipsis = !text.substring(mark, marksEnd).contains(_strongMark);
    return !((quoted || isEllipsis) && _isLowercase(next));
  }
  if (quoted) return !_isLowercase(next);

  var wordStart = mark;
  while (wordStart > start &&
      !_isSpace(text.codeUnitAt(wordStart - 1)) &&
      !_openers.contains(text.codeUnitAt(wordStart - 1))) {
    wordStart--;
  }
  final word = text.substring(wordStart, mark);
  if (_listNumber.hasMatch(word)) {
    return text.substring(start, wordStart).trim().isNotEmpty;
  }
  if (_initial.hasMatch(word)) return word == 'I';
  final lower = word.toLowerCase();
  if (_leadingAbbreviations.contains(lower)) return false;
  if (_numberAbbreviations.contains(lower)) return !_isDigit(next);
  if (_otherAbbreviations.contains(lower) ||
      _dottedAbbreviation.hasMatch(word)) {
    return !_isLowercase(next) && !_isDigit(next);
  }
  return true;
}

final _strongMark = RegExp('[!?]');

/// Xuống dòng là hết câu (tiêu đề, danh sách), trừ khi câu rõ ràng còn tiếp vì
/// văn bản dán vào bị ngắt dòng giữa chừng.
bool _breaksAtNewline(String text, int newline) {
  final next = _nextCharacter(text, newline);
  if (next == null || _isLowercase(next)) return false;
  var last = newline - 1;
  while (last >= 0 && _isSpace(text.codeUnitAt(last))) {
    last--;
  }
  return last < 0 || text.codeUnitAt(last) != _comma;
}

/// Ký tự đầu tiên từ [from] mà không phải khoảng trắng hay ngoặc mở.
String? _nextCharacter(String text, int from) {
  for (var i = from; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (!_isSpace(code) && !_openers.contains(code)) return text[i];
  }
  return null;
}

int _skip(String text, int from, Set<int> codes) {
  var i = from;
  while (i < text.length && codes.contains(text.codeUnitAt(i))) {
    i++;
  }
  return i;
}

bool _isLowercase(String char) => char != char.toUpperCase();

bool _isDigit(String char) {
  final code = char.codeUnitAt(0);
  return code >= 0x30 && code <= 0x39;
}

// Ngoài ASCII mới cần regex.
bool _isSpace(int code) => code < 0x80
    ? code == 0x20 || (code >= 0x09 && code <= 0x0D)
    : _space.hasMatch(String.fromCharCode(code));

/// Chữ hoặc số. Ngoài ASCII thì mọi ký tự không phải dấu câu đều tính.
bool _isWordCharacter(int code) => code < 0x80
    ? (code >= 0x30 && code <= 0x39) ||
          (code >= 0x41 && code <= 0x5A) ||
          (code >= 0x61 && code <= 0x7A)
    : code >= 0xC0 && (code < 0x2000 || code > 0x206F) && code != 0x3000;
