/// Tìm số giây trong câu dẫn tiếng Anh, để câu nói đúng thời gian im lặng thật.
library;

const _units = {
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, //
  'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12,
  'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'sixteen': 16,
  'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
};
const _tens = {
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60, //
  'seventy': 70, 'eighty': 80, 'ninety': 90,
};

/// Số viết bằng chữ số, bằng tag `{digits:}` hoặc bằng chữ, theo sau là đơn vị.
/// "26 to 30" không có đơn vị nên không phải thời gian.
final _duration = RegExp(
  r'(?:\{\s*digits\s*:\s*(?<tag>\d[\d ]*?)\s*\}'
  r'|(?<![\d.,:])(?<number>\d+(?:[.,]\d+)?)'
  r'|\b(?<word>half an?|(?:(?:an?|one) hundred(?: and)?[ -])?'
  '(?:(?:${_tens.keys.join('|')})(?:[ -](?:${_units.keys.join('|')}))?'
  '|${_units.keys.join('|')})'
  r'(?: and a half)?|(?:an?|one) hundred|an?))'
  r'\}?[\s-]*(?<unit>seconds?|secs?|minutes?|mins?)\b'
  r'(?<half> and a half)?',
  caseSensitive: false,
);

/// Hai khoảng liền nhau là một: "1 minute and 30 seconds".
final _joiner = RegExp(r'^,?\s*(?:and\s+)?$', caseSensitive: false);

typedef _Mention = ({double seconds, int? start, int? end});

/// Mọi khoảng thời gian trong [text]. Có `start` và `end` khi là một số giây viết
/// bằng chữ số, tức là đổi được mà không phải viết lại câu.
List<_Mention> _mentions(String text) {
  final found = <_Mention>[];
  int? lastMinuteEnd;
  for (final match in _duration.allMatches(text)) {
    final unit = match.namedGroup('unit')!.toLowerCase();
    final isMinute = unit.startsWith('m');
    final word = match.namedGroup('word')?.toLowerCase();
    // "a second time", "the one second": không phải thời gian.
    if (!isMinute && word != null && !unit.endsWith('s')) continue;
    final digits = match.namedGroup('tag') ?? match.namedGroup('number');
    final amount =
        (word == null
            ? double.parse(digits!.replaceAll(' ', '').replaceAll(',', '.'))
            : _wordValue(word)) +
        (match.namedGroup('half') == null ? 0 : 0.5);
    final seconds = isMinute ? amount * 60 : amount;
    if (!isMinute &&
        lastMinuteEnd != null &&
        _joiner.hasMatch(text.substring(lastMinuteEnd, match.start))) {
      final minutes = found.removeLast();
      found.add((seconds: minutes.seconds + seconds, start: null, end: null));
      lastMinuteEnd = null;
      continue;
    }
    final start = digits == null || isMinute
        ? null
        : text.indexOf(digits, match.start);
    found.add((
      seconds: seconds,
      start: start,
      end: start == null ? null : start + digits!.length,
    ));
    lastMinuteEnd = isMinute ? match.end : null;
  }
  return found;
}

double _wordValue(String word) {
  if (word.startsWith('half')) return 0.5;
  var value = 0.0;
  if (word.endsWith(' and a half')) {
    value += 0.5;
    word = word.substring(0, word.length - ' and a half'.length);
  }
  if (word == 'a' || word == 'an') return value + 1;
  final hundred = word.indexOf('hundred');
  if (hundred >= 0) {
    value += 100;
    word = word.substring(hundred + 'hundred'.length);
  }
  for (final part in word.split(RegExp('[ -]'))) {
    value += _tens[part] ?? _units[part] ?? 0;
  }
  return value;
}

/// Đổi [from] giây thành [to] giây trong [text]. Chỉ đổi khi [from] viết bằng chữ
/// số và có đúng một chỗ; số viết bằng chữ hay "1 minute" thì giữ nguyên, để
/// giáo viên tự sửa theo cảnh báo của [hasOtherSeconds].
String replaceSeconds(String text, int from, int to) {
  final old = _mentions(text).where((m) => m.seconds == from).toList();
  if (old case [(seconds: _, :final start?, :final end?)]) {
    return text.replaceRange(start, end, '$to');
  }
  return text;
}

/// [text] có nói một khoảng thời gian khác [seconds] giây.
bool hasOtherSeconds(String text, int seconds) =>
    _mentions(text).any((mention) => mention.seconds != seconds);
