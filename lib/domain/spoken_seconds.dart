/// Tìm số giây trong câu dẫn tiếng Anh, để câu nói đúng thời gian im lặng thật.
///
/// Sửa nhầm chữ của giáo viên là lỗi nặng, báo thừa thì không sao. Vì vậy chỉ
/// cụm khớp [_exact] mới được đổi số hay tính là đúng; mọi chữ "second", "minute"
/// khác mà [_countUnits] đếm được thì để giáo viên tự kiểm.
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

/// Một thời gian viết trọn: "30 seconds", "{digits:30} more seconds",
/// "forty-five seconds'", "half a minute".
final _exact = () {
  final ones = _ones.join('|');
  final tens = _tens.join('|');
  final number = '(?:[\\d½¼¾]|\\b(?:$ones|$tens|half|hundred|thousand)\\b)';
  const hyphen = r'[-\u2010\u2011]';
  const space = r'[^\S\r\n]+';
  return RegExp(
    // Đứng đầu câu, sau khoảng trắng hoặc dấu mở; không phải phần cuối của một
    // số dài hơn: "10 to 30", "one hundred and twenty".
    '(?<=^|[\\s(\\[“‘"\'])'
    '(?<!$number[\\s\\p{Pd}]*(?:(?:to|or|and|point)\\s+)?)'
    '(?:(?<open>\\{\\s*digits\\s*:\\s*)(?<tag>\\d+)\\s*\\}|(?<digits>\\d+)'
    '|(?<tens>$tens)(?:(?:$hyphen|$space)(?<rest>$ones))?|(?<ones>$ones)'
    '|(?<half>half an?))'
    '(?:(?:$hyphen|$space)(?:more|extra|full|whole|additional|further|short))?'
    '(?<gap>$hyphen|$space)'
    '(?:(?<second>seconds?|secs?)|(?<minute>minutes?|mins?))'
    // Hết từ, và không kể tiếp phần lẻ: "one minute and a half".
    "(?:['’]s)?(?!['’]?[\\p{L}\\p{M}\\p{N}\\p{Cf}])"
    '(?![\\s,]*(?:and\\s+)?(?:an?\\s+)?$number)',
    caseSensitive: false,
    unicode: true,
  );
}();

/// Mọi chữ có thể là đơn vị, không nằm trong từ dài hơn như "minimum" hay
/// "secondary". Dấu nháy dạng chữ (ʼ) không tính là chữ cái.
final _anyUnit = RegExp(
  r'(?<![\p{Lu}\p{Ll}\p{Lt}\p{Lo}])(?:seconds?|secs?|minutes?|mins?|(?<=\d)s)'
  r'(?![\p{Lu}\p{Ll}\p{Lt}\p{Lo}])',
  caseSensitive: false,
  unicode: true,
);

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
    final unit = (group('second') ?? group('minute'))!;
    // "Part 30 second" không phải 30 giây; "30-second" thì phải.
    if (amount > 1 &&
        (unit == 'second' || unit == 'minute') &&
        group('gap')!.trim().isEmpty) {
      continue;
    }
    final isSecond = group('second') != null;
    yield (
      seconds: isSecond ? amount : amount * 60,
      start: digits != null && isSecond
          ? match.start + (group('open')?.length ?? 0)
          : null,
    );
  }
}

int _countUnits(String text) => max(
  _anyUnit.allMatches(text).length,
  _anyUnit.allMatches(text.replaceAll(_invisible, '')).length,
);

/// Đổi [from] giây thành [to] giây khi đó là thời gian duy nhất trong [text] và
/// viết bằng chữ số. Không thì trả lại y nguyên.
String replaceSeconds(String text, int from, int to) {
  if (_countUnits(text) != 1) return text;
  final time = _exactTimes(text).firstOrNull;
  if (time == null || time.seconds != from) return text;
  final start = time.start;
  if (start == null || !text.startsWith('$from', start)) return text;
  return text.replaceRange(start, start + '$from'.length, '$to');
}

/// [text] có nhắc tới thời gian mà không chắc là đúng [seconds] giây.
bool hasUnclearSeconds(String text, int seconds) =>
    _exactTimes(text).where((time) => time.seconds == seconds).length <
    _countUnits(text);
