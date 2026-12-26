/// Tìm số giây trong câu dẫn tiếng Anh, để câu nói đúng thời gian im lặng thật.
///
/// Sửa nhầm chữ của giáo viên là lỗi nặng, báo thừa thì không sao. Vì vậy chỉ khi
/// [_countUnits] đếm được đúng một thời gian và nó khớp [_exact] thì mới được đổi
/// số hay tính là đúng; còn lại để giáo viên tự kiểm.
library;

import 'dart:math';

const _ones = [
  'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', //
  'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen',
  'seventeen', 'eighteen', 'nineteen',
];
const _tens = [
  'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', //
  'ninety',
];

final _onesPattern = _ones.join('|');
final _tensPattern = _tens.join('|');
const _between = 'more|extra|full|whole|additional|further|short';
const _hyphen = r'[-\u2010\u2011]';
const _space = r'[^\S\r\n]+';

/// Một thời gian viết trọn: "30 seconds", "{digits:30} more seconds", "30 s",
/// "forty-five seconds'", "half a minute".
final _exact = () {
  final ones = _onesPattern;
  final tens = _tensPattern;
  final number = '(?:[\\d½¼¾]|\\b(?:$ones|$tens|half|hundred|thousand)\\b)';
  return RegExp(
    // Đứng đầu câu, sau khoảng trắng hoặc dấu mở; không phải phần cuối của một
    // số dài hơn: "10 to 30", "one hundred and twenty".
    '(?<=^|[\\s(\\[“‘"\'])'
    '(?<!$number[\\s\\p{Pd}]*(?:(?:to|or|and|point)\\s+)?)'
    '(?:(?<open>\\{\\s*digits\\s*:\\s*)(?<tag>\\d+)\\s*\\}|(?<digits>\\d+)'
    '|(?<tens>$tens)(?:(?:$_hyphen|$_space)(?<rest>$ones))?|(?<ones>$ones)'
    '|(?<half>half an?))'
    '(?:(?:$_hyphen|$_space)(?:$_between))?'
    '(?:(?<gap>$_hyphen|$_space)'
    '(?:(?<second>seconds?|secs?)|(?<minute>minutes?|mins?))'
    '|(?:$_space)?(?<s>s))'
    // Hết từ, và không kể tiếp phần lẻ: "one minute and a half".
    "(?:['’]s)?(?!['’]?[\\p{L}\\p{M}\\p{N}\\p{Cf}])"
    '(?![\\s,]*(?:and\\s+)?(?:an?\\s+)?$number)',
    caseSensitive: false,
    unicode: true,
  );
}();

/// "in the 30s", "in her 30s": thập niên hoặc tuổi.
final _decade = RegExp(
  r'\b(?:the|his|her|their|my|your|our|its|early|mid|late)[\s\p{Pd}]+$',
  caseSensitive: false,
  unicode: true,
);

/// Mọi chữ có thể là đơn vị, không nằm trong từ dài hơn như "minimum" hay
/// "secondary"; "s" và "m" chỉ tính khi theo sau một số. Dấu nháy dạng chữ (ʼ)
/// không tính là chữ cái.
final _anyUnit = RegExp(
  r'(?<![\p{Lu}\p{Ll}\p{Lt}\p{Lo}])'
  '(?:seconds?|secs?|minutes?|mins?|hours?|hrs?'
  '|(?<=(?:[\\d½¼¾}]|\\b(?:$_onesPattern|$_tensPattern|$_between))'
  '(?:\\p{Pd}|$_space)*)[sm])'
  r'(?![\p{Lu}\p{Ll}\p{Lt}\p{Lo}])',
  caseSensitive: false,
  unicode: true,
);

final _digits = RegExp(r'\d+');

/// Ký tự ẩn, ví dụ dấu nối mềm khi dán từ Word.
final _invisible = RegExp(r'\p{Cf}', unicode: true);

/// Các cụm chắc chắn trong [text]: số giây, và chỗ của con số khi đổi được.
Iterable<({double seconds, int? start})> _exactTimes(String text) sync* {
  for (final match in _exact.allMatches(text)) {
    String? group(String name) => match.namedGroup(name)?.toLowerCase();
    final digits = group('tag') ?? group('digits');
    final amount = switch (digits) {
      final digits? => double.parse(digits),
      null when group('half') != null => 0.5,
      // indexOf là -1 khi không có hàng đó.
      null =>
        (group('tens') == null ? 0 : 20 + 10 * _tens.indexOf(group('tens')!)) +
            1.0 +
            _ones.indexOf(group('rest') ?? group('ones') ?? ''),
    };
    final isMinute = group('minute') != null;
    final unit = group('minute') ?? group('second');
    // "Part 30 second" không phải 30 giây; "30-second" thì phải.
    if (amount > 1 &&
        (unit == 'second' || unit == 'minute') &&
        group('gap')!.trim().isEmpty) {
      continue;
    }
    if (unit == null && _decade.hasMatch(text.substring(0, match.start))) {
      continue;
    }
    yield (
      seconds: isMinute ? amount * 60 : amount,
      start: digits != null && !isMinute
          ? match.start + (group('open')?.length ?? 0)
          : null,
    );
  }
}

int _countUnits(String text) => max(
  _anyUnit.allMatches(text).length,
  _anyUnit.allMatches(text.replaceAll(_invisible, '')).length,
);

/// Thời gian duy nhất trong [text], khi chắc chắn.
({double seconds, int? start})? _onlyTime(String text) =>
    _countUnits(text) == 1 ? _exactTimes(text).firstOrNull : null;

/// Đổi [from] giây thành [to] giây khi đó là thời gian duy nhất trong [text] và
/// viết bằng chữ số. Không thì trả lại y nguyên.
String replaceSeconds(String text, int from, int to) {
  final time = _onlyTime(text);
  final start = time?.start;
  if (start == null || time?.seconds != from) return text;
  return text.replaceFirst(_digits, '$to', start);
}

/// [text] có nhắc tới thời gian mà không chắc là nói đúng một lần, đúng [seconds]
/// giây. Hai thời gian thì luôn báo, vì học sinh có thể nghe thành tổng.
bool hasUnclearSeconds(String text, int seconds) =>
    _countUnits(text) > 0 && _onlyTime(text)?.seconds != seconds;
