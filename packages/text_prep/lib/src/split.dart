import 'dart:math';

import 'tags.dart';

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

/// Số ký tự tối đa của một câu. Câu dài hơn được cắt tiếp ở dấu câu bên trong.
const maxSentenceLength = 400;

/// Tách một đoạn thành các câu, giữ nguyên chữ và bỏ khoảng trắng hai đầu câu.
/// Dấu câu và ký hiệu đứng riêng nằm chung với câu bên cạnh. Không câu nào dài
/// quá [maxSentenceLength], trong đó tag chỉ tính phần chữ hiện ra và
/// `[pause N]` tính một ký tự: đổi số giây không được dời chỗ cắt. Dòng trống
/// luôn hết câu khi [source] có `[pause N]`. Tag không bao giờ bị cắt đôi; `[pause N]` giữa hai
/// câu nằm ở đầu câu sau, đứng một mình trong đoạn thì thành một phần tử riêng.
List<String> splitSentences(String source) {
  // Dấu câu trong tag không được cắt câu, nên tìm chỗ cắt trên bản che tag.
  final masked = _Masked(source);
  final paragraph = masked.text;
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
      final isBlankLine =
          masked.hasPause && paragraph.substring(i + 1, end).contains('\n');
      if (hasWord && (isBlankLine || _breaksAtNewline(paragraph, i))) {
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
    final sentence = masked.source(start, end).trim();
    if (sentence.isNotEmpty) {
      sentences.addAll(splitLong(sentence, maxSentenceLength));
    }
    start = end;
  }
  return sentences;
}

/// Văn bản đã che tag. `[pause N]` thành một khoảng trắng; tag khác thành một từ
/// thường dài bằng chữ nó hiện ra, viết hoa hay thường như chữ đầu tiên. Từ đó có
/// ít nhất ba ký tự, để dấu chấm sau `{spell:B}` không bị coi là của tên viết
/// tắt. Nhờ vậy cách viết cú pháp không ảnh hưởng tới chỗ cắt. Tag quá dài thì để nguyên.
class _Masked {
  _Masked(this._source) {
    final out = StringBuffer();
    var end = 0;
    for (final tag in scanTags(_source)) {
      final length = tag.end - tag.start;
      if (length > maxTagLength) continue;
      out.write(_source.substring(end, tag.start));
      end = tag.end;
      final start = out.length;
      if (tag.problem != null) {
        out.write('X'.padRight(length, 'x'));
      } else if (tag.kind == TagKind.pause) {
        out.write(' ');
        hasPause = true;
      } else {
        final first = tag.display[0];
        out.write(
          (_word.hasMatch(first) || _isDigit(first) ? first : 'X').padRight(
            max(3, tag.display.length),
            'x',
          ),
        );
      }
      tags.add((start: start, end: out.length, tag: tag));
    }
    out.write(_source.substring(end));
    text = '$out';
  }

  final String _source;
  late final String text;
  bool hasPause = false;

  /// Vị trí của từng tag trong [text].
  final tags = <({int start, int end, InlineTag tag})>[];

  /// Chữ gốc của [text] từ [from] tới [to], hai chỗ không nằm trong tag nào.
  String source(int from, int to) =>
      _source.substring(_sourceOffset(from), _sourceOffset(to));

  int _sourceOffset(int offset) {
    // Tag cuối cùng kết thúc trước hoặc ngay tại [offset].
    var low = 0;
    var high = tags.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (tags[middle].end <= offset) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    if (low == 0) return offset;
    final (start: _, :end, :tag) = tags[low - 1];
    return offset - end + tag.end;
  }

  /// [cut] dời ra khỏi tag nó cắt trúng, nhưng không lùi về tới [from].
  int outsideTags(int from, int cut) {
    for (final (:start, :end, tag: _) in tags) {
      if (start >= cut) break;
      if (end > cut) return start > from ? start : end;
    }
    return cut;
  }
}

/// Cắt [text] thành các phần dài tối đa [max] mã UTF-16, ưu tiên cắt sau dấu
/// câu, rồi tới khoảng trắng. Chỉ một từ dài hơn [max] mới bị cắt giữa chừng.
/// Tag nguyên vẹn không bị cắt đôi và được tính theo độ dài chữ nó hiện ra.
List<String> splitLong(String text, int max) {
  if (text.isEmpty) return const [];
  final masked = _Masked(text);
  final plain = masked.text;
  final parts = <String>[];
  // Phần đang xét bắt đầu ở [from], có chữ từ [start].
  var from = 0;
  var start = 0;
  while (plain.length - start > max) {
    // Khoảng trắng nằm ngay sau phần dài đúng [max] vẫn là chỗ cắt được.
    final window = plain.substring(start, start + max + 1);
    var cut = window.lastIndexOf(_pause) + 1;
    if (cut == 0) cut = window.lastIndexOf(_space);
    if (cut <= 0) {
      cut = max;
      // Không cắt đôi một emoji, không tách dấu rời khỏi chữ.
      while (cut > 1 && _joinsPrevious(plain, start + cut)) {
        cut--;
      }
      if (cut == 1) cut = max;
    }
    final end = masked.outsideTags(start, start + cut);
    parts.add(masked.source(from, end).trim());
    from = start = end;
    while (start < plain.length && _isSpace(plain.codeUnitAt(start))) {
      start++;
    }
  }
  final rest = masked.source(from, plain.length);
  parts.add(from == 0 ? rest : rest.trimLeft());
  return [
    for (final part in parts)
      if (part.isNotEmpty) part,
  ];
}

/// Dấu câu có khoảng trắng theo sau, nên không cắt "1,000" hay "7:45".
final _pause = RegExp(r'[,;:.!?…–—](?=\s)');
final _mark = RegExp(r'^\p{M}', unicode: true);

bool _joinsPrevious(String text, int index) {
  final code = text.codeUnitAt(index);
  return (code >= 0xDC00 && code <= 0xDFFF) ||
      (code >= 0x300 && _mark.hasMatch(text.substring(index, index + 1)));
}

final _blankLines = RegExp(r'\n[^\S\n]*\n\s*');
final _space = RegExp(r'\s');

const _newline = 0x0A;
const _comma = 0x2C;
final _terminators = '.!?…'.codeUnits.toSet();
final _closers = '"\'”’)]»'.codeUnits.toSet();
final _openers = '"\'“‘([«'.codeUnits.toSet();

/// Từ hay mở đầu câu. Dùng khi chữ viết hoa sau dấu chấm có thể là tên riêng:
/// "the U.S. Army" và "in the U.S. They".
const _sentenceStarters = {
  'The', 'This', 'That', 'These', 'Those', 'There', 'It', 'He', 'She', //
  'We', 'They', 'You', 'I', 'My', 'Your', 'His', 'Her', 'Our', 'Their',
  'Its', 'In', 'On', 'At', 'For', 'From', 'After', 'Before', 'When', 'While',
  'If', 'Then', 'Now', 'Next', 'But', 'And', 'So', 'Or', 'However', 'What',
  'Where', 'Who', 'Why', 'How', 'Which', 'Is', 'Are', 'Do', 'Does', 'Did',
  'Can', 'Could', 'Please', 'Let', 'Some', 'Many', 'Most', 'All', 'Yes',
  'No', 'Today', 'Every', 'Each', 'Both', 'Because', 'As', 'Although',
  'Life', 'Last',
};

/// Từ đứng trước một chữ cái làm nhãn: "Plan B", "Room C".
const letterLabels = {
  'plan', 'option', 'vitamin', 'group', 'class', 'section', 'room', 'part', //
  'type', 'team', 'block', 'gate', 'platform', 'building', 'answer', 'letter',
  'point',
  'grade',
  'unit',
  'picture',
  'box',
  'hall',
  'zone',
  'exit',
  'hepatitis',
};

final _calendar = RegExp(
  r'(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)days?\b|'
  '(?:January|February|March|April|May|June|July|August|September|October|'
  r'November|December|GMT|BST|EST|PST)\b',
);

/// Lời thoại rồi tới người nói: `"Where are you?" Anna asked.`
final _reporting = RegExp(
  r'\s+(?:(?:Mr|Mrs|Ms|Dr)\.?\s+)?\p{Lu}[\p{L}\p{M}’'
  "'"
  r'-]*(?:\s+\p{Lu}[\p{L}\p{M}-]*)?\s+'
  '(?:said|says|asked|asks|replied|answered|shouted|cried|called|whispered|'
  r'added|explained|thought|exclaimed|wondered|laughed|smiled)\b',
  unicode: true,
);

/// Hai câu dính nhau vì thiếu dấu cách: "animals.We". Tên miền thì không.
final _gluedStart = RegExp(
  r"(?=[\[{])|\p{Lu}\p{M}*(?:\p{Ll}[\p{L}\p{M}'’]*(?!\.\p{Ll})(?![\p{L}\p{M}/@])|(?=[\s'’]))",
  unicode: true,
);
final _gluedEnd = RegExp(
  r"^[\p{L}\p{M}'’-]*(?:\p{Ll}\p{M}*){2}$|^\d+$",
  unicode: true,
);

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
  'rd',
  'tel',
  'ext',
  'min',
  'mins',
  'hr',
  'hrs',
  'sec',
  'secs',
  'kg',
  'km',
  'cm',
  'ft',
  'lb',
  'lbs',
  'oz',
  'jan',
  'feb',
  'mar',
  'apr',
  'jun',
  'jul',
  'aug',
  'sept',
  'oct', 'nov', 'dec',
};
final _dash = RegExp('[-–—/]');
final _weekday = RegExp(r'^(?:Mon|Tues?|Wed|Thu(?:rs?)?|Fri|Sat|Sun)$');
final _country = RegExp(
  r'^(?:(?:\p{Lu}\p{M}*\.)+\p{Lu}\p{M}*|Ph\.D)$',
  unicode: true,
);
final _word = RegExp(r"[\p{L}\p{M}'’]+", unicode: true);
final _dottedAbbreviation = RegExp(
  r'^(\p{L}\p{M}*\.)+\p{L}\p{M}*$',
  unicode: true,
);
final _listNumber = RegExp(r'^\d+$');
final _initial = RegExp(r'^\p{L}\p{M}*$', unicode: true);

/// Dấu câu nằm ở [mark]..[marksEnd], ngoặc đóng ngay sau nó tới [end].
bool _isSentenceEnd(String text, int start, int mark, int marksEnd, int end) {
  final glued = end < text.length && !_isSpace(text.codeUnitAt(end));
  if (glued && _gluedStart.matchAsPrefix(text, end) == null) return false;
  final next = _nextCharacter(text, end);
  // Hết đoạn: vòng lặp chính tự đóng câu cuối.
  if (next == null) return false;
  var wordStart = mark;
  while (wordStart > start &&
      !_isSpace(text.codeUnitAt(wordStart - 1)) &&
      // Dấu nháy trong "Tom's", "don't" không mở lời thoại.
      (!_openers.contains(text.codeUnitAt(wordStart - 1)) ||
          _isApostrophe(text, wordStart - 1))) {
    wordStart--;
  }
  final word = text.substring(wordStart, mark);
  if (glued && !_gluedEnd.hasMatch(word)) return false;
  final quoted = end > marksEnd;
  if (quoted && _reporting.matchAsPrefix(text, end) != null) return false;
  final isPeriod = marksEnd == mark + 1 && text[mark] == '.';
  if (!isPeriod) {
    final isEllipsis = !text.substring(mark, marksEnd).contains(_strongMark);
    return !((quoted || isEllipsis) && _isLowercase(next));
  }
  if (quoted) return !_isLowercase(next);

  if (_listNumber.hasMatch(word)) {
    return text.substring(start, wordStart).trim().isNotEmpty;
  }
  if (_initial.hasMatch(word)) {
    if (word == 'I') return true;
    final previous = _word
        .allMatches(text.substring(start, wordStart))
        .lastOrNull?[0]
        ?.toLowerCase();
    return letterLabels.contains(previous) && !_isLowercase(next) ||
        const {'is', 'or', 'and'}.contains(previous) &&
            _startsSentence(text, end);
  }
  final lower = word.toLowerCase();
  if (lower == 'st' && _startsSentence(text, end)) return true;
  if (_leadingAbbreviations.contains(lower)) return false;
  if (_numberAbbreviations.contains(lower)) return !_isDigit(next);
  if (_country.hasMatch(word)) return _startsSentence(text, end);
  // "Mon.–Fri." xét theo phần sau gạch ngang.
  final last = word.split(_dash).last;
  if (_otherAbbreviations.contains(last.toLowerCase()) ||
      _weekday.hasMatch(last) ||
      _dottedAbbreviation.hasMatch(word)) {
    return !_isLowercase(next) &&
        !_isDigit(next) &&
        _calendar.matchAsPrefix(text, _skipSpaces(text, end)) == null;
  }
  return true;
}

bool _isApostrophe(String text, int i) =>
    i > 0 && "'‘".contains(text[i]) && _isWordCharacter(text.codeUnitAt(i - 1));

bool _startsSentence(String text, int from) => _sentenceStarters.contains(
  _word
      .matchAsPrefix(text, _skipSpaces(text, from))?[0]
      ?.split(RegExp("['’]"))
      .first,
);

int _skipSpaces(String text, int from) {
  var i = from;
  while (i < text.length &&
      (_isSpace(text.codeUnitAt(i)) || _openers.contains(text.codeUnitAt(i)))) {
    i++;
  }
  return i;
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
  final i = _skipSpaces(text, from);
  return i < text.length ? text[i] : null;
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
