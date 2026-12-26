/// Tìm số giây trong câu dẫn tiếng Anh, để câu nói đúng thời gian im lặng thật.
///
/// Hai lớp độc lập. [_mentions] tách từ để hiểu con số đi với mỗi đơn vị.
/// [_countUnits] chỉ đếm chữ "second", "minute" trên câu gốc; chỗ nào lớp đầu
/// không xác nhận được thì giáo viên thấy cảnh báo. Báo thừa tốt hơn là để học
/// sinh nghe sai thời gian.
library;

import 'dart:math';

const _numbers = {
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, //
  'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12,
  'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'sixteen': 16,
  'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20, 'thirty': 30,
  'forty': 40, 'fifty': 50, 'sixty': 60, 'seventy': 70, 'eighty': 80,
  'ninety': 90, 'hundred': 100,
};
const _articles = {'a', 'an'};

/// Số giây của mỗi đơn vị. "30s" chỉ tính khi viết liền sau số.
const _units = {
  'second': 1, 'seconds': 1, 'sec': 1, 'secs': 1, 's': 1, //
  'minute': 60, 'minutes': 60, 'min': 60, 'mins': 60,
};
const _singular = {'second', 'minute'};

/// Từ đứng giữa cho thấy con số đếm thứ khác: "questions 21 to 30 for several
/// seconds".
const _breaks = {
  'in', 'for', 'within', 'of', 'to', 'per', 'every', 'after', 'the', //
  'several', 'few', 'some',
};

/// Dấu dính liền trước chữ số thì là một phần của số.
const _numberMarks = {'.', ',', ':', '/'};

/// Số từ tối đa giữa con số và đơn vị: "30 more seconds".
const _maxGap = 3;

/// Tag `{digits:30}`, cụm số ("30", "1:30", "10-30"), từ, hoặc dấu câu. Khoảng
/// trắng và dấu nối giữa hai từ thì bỏ qua.
final _token = RegExp(
  r'\{\s*digits\s*:\s*(?<tag>\d+)\s*\}'
  r'|(?<number>[\d½¼¾](?:[\d½¼¾:/.,\u2010-\u2015-]*[\d½¼¾])?)'
  r"|(?<word>[\p{L}\p{M}]+(?:['’][\p{L}\p{M}]+)*)"
  r'|(?<mark>(?<=\S)[-\u2010\u2011](?=\S)|\S)',
  caseSensitive: false,
  unicode: true,
);

/// "30,000" không phải số thập phân.
final _plainNumber = RegExp(r'^\d+(?:[.,]\d{1,2})?$');
final _possessive = RegExp(r"['’]s$");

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
final _joiningHyphen = RegExp(r'^[-\u2010\u2011]$');

class _Token {
  _Token(this.text, this.start, {this.isDigits = false, this.isWord = false});

  final String text;
  final int start;
  final bool isDigits;
  final bool isWord;

  int get end => start + text.length;
  bool get isNumber => isDigits || _numbers.containsKey(text) || text == 'half';
}

/// [seconds] là null khi không chắc là bao lâu. [digits] là chỗ sửa được số giây
/// mà không phải viết lại câu. [units] là số đơn vị đã gộp vào đây.
typedef _Mention = ({double? seconds, _Token? digits, int units});

const _Mention _unclear = (seconds: null, digits: null, units: 1);

List<_Token> _tokens(String text) => [
  for (final match in _token.allMatches(text))
    if (match.namedGroup('tag') case final tag?)
      _Token(tag, text.indexOf(tag, match.start), isDigits: true)
    else if (match.namedGroup('number') case final number?)
      _Token(number, match.start, isDigits: true)
    else if (match.namedGroup('word') case final word?)
      _Token(
        word.toLowerCase().replaceFirst(_possessive, ''),
        match.start,
        isWord: true,
      )
    else if (match.namedGroup('mark') case final mark?)
      // Dấu nối đứng riêng giữa hai khoảng trắng là gạch ngang của câu.
      if (!_joiningHyphen.hasMatch(mark) || _isAlone(text, match.start))
        _Token(mark, match.start),
];

bool _isAlone(String text, int at) =>
    at == 0 ||
    at == text.length - 1 ||
    text[at - 1].trim().isEmpty ||
    text[at + 1].trim().isEmpty;

/// Mọi chỗ nhắc tới giây hoặc phút trong [text].
List<_Mention> _mentions(String text) {
  final tokens = _tokens(text);
  final mentions = <_Mention>[];
  // Phút vừa đọc, chờ ghép với số giây theo sau: "1 minute and 30 seconds".
  int? minuteAt;
  for (final (i, token) in tokens.indexed) {
    final unit = _units[token.text];
    if (unit == null || !token.isWord) continue;
    if (token.text == 's' &&
        (i == 0 ||
            !tokens[i - 1].isDigits ||
            tokens[i - 1].end != token.start)) {
      continue;
    }
    // "a quarter of a minute", "a minute and a quarter".
    if (tokens.any((t) => t.text.startsWith('quarter'))) {
      mentions.add(_unclear);
      continue;
    }
    final (first, amount, digits) = _amountBefore(tokens, i);
    var seconds = amount == null ? null : amount * unit;
    if (seconds != null && _hasHalfAfter(tokens, i)) seconds += unit / 2;
    if (unit == 1 && minuteAt != null && _isJoined(tokens, minuteAt, first)) {
      final minutes = mentions.removeLast().seconds;
      mentions.add((
        seconds: minutes == null || seconds == null ? null : minutes + seconds,
        digits: null,
        units: 2,
      ));
      minuteAt = null;
      continue;
    }
    mentions.add((
      seconds: seconds,
      digits: unit == 1 ? digits : null,
      units: 1,
    ));
    minuteAt = unit == 60 ? i : null;
  }
  return mentions;
}

/// Con số đi với đơn vị ở [unitAt]: chỗ bắt đầu, giá trị, và token chữ số nếu nó
/// chỉ là một số. Giá trị null khi không có hoặc không hiểu chắc.
(int, double?, _Token?) _amountBefore(List<_Token> tokens, int unitAt) {
  final isSingular = _singular.contains(tokens[unitAt].text);
  var last = unitAt - 1;
  var isHalfA = false;
  while (last >= 0 && !tokens[last].isNumber) {
    final token = tokens[last];
    if (_articles.contains(token.text)) {
      // "a minute", nhưng không phải "a few minutes" hay "half of a minute".
      if (last > 0 && tokens[last - 1].text == 'half') {
        last--;
        isHalfA = true;
        break;
      }
      final isOne =
          last == unitAt - 1 &&
          (last == 0 || !{'of', 'half'}.contains(tokens[last - 1].text));
      return (last, isOne ? 1 : null, null);
    }
    if (!token.isWord ||
        _units.containsKey(token.text) ||
        _breaks.contains(token.text) ||
        unitAt - last > _maxGap) {
      return (last, null, null);
    }
    last--;
  }
  if (last < 0) return (0, null, null);

  // Lấy cả cụm số: "one hundred and twenty", "1 and a half".
  var first = last;
  for (var i = last - 1; i >= 0; i--) {
    if (tokens[i].isNumber) {
      first = i;
    } else if (tokens[i].text != 'and' && !_articles.contains(tokens[i].text)) {
      break;
    }
  }
  if (first > 0 &&
      _articles.contains(tokens[first - 1].text) &&
      {'half', 'hundred'}.contains(tokens[first].text)) {
    first--;
  }
  // "Q30", ".30", "30th": không phải một số đứng riêng.
  if (first > 0 &&
          tokens[first - 1].end == tokens[first].start &&
          (tokens[first - 1].isWord ||
              _numberMarks.contains(tokens[first - 1].text)) ||
      last < unitAt - 1 &&
          tokens[last].isDigits &&
          tokens[last + 1].start == tokens[last].end) {
    return (first, null, null);
  }
  final run = tokens.sublist(first, last + 1);
  final amount = _parse([for (final token in run) token.text]);
  // "30 the second part" không phải 30 giây; "30-second" và "one more minute" thì
  // phải.
  if (isSingular && last < unitAt - 1 && !isHalfA && amount != 1) {
    return (first, null, null);
  }
  return (
    first,
    amount,
    run.length == 1 && run.single.isDigits ? run.single : null,
  );
}

double? _parse(List<String> words) {
  if (words case [...final whole, 'and', 'a', 'half'] when whole.isNotEmpty) {
    final value = _parse(whole);
    return value == null ? null : value + 0.5;
  }
  if (words case ['half'] || ['a', 'half']) return 0.5;
  if (words case [final number] when _plainNumber.hasMatch(number)) {
    return double.parse(number.replaceAll(',', '.'));
  }
  return switch (words) {
    ['a' || 'one', 'hundred'] => 100,
    ['a' || 'one', 'hundred', 'and', ...final rest] => _plus(100, rest),
    ['a' || 'one', 'hundred', ...final rest] => _plus(100, rest),
    _ => _plus(0, words),
  };
}

/// [base] cộng số dưới một trăm viết bằng chữ.
double? _plus(double base, List<String> words) {
  final values = [for (final word in words) _numbers[word] ?? 100];
  return switch (values) {
    [final value] when value < 100 => base + value,
    [final tens, final ones] when tens >= 20 && tens < 100 && ones < 10 =>
      base + tens + ones,
    _ => null,
  };
}

/// "a minute and a half".
bool _hasHalfAfter(List<_Token> tokens, int unitAt) =>
    unitAt + 3 < tokens.length &&
    tokens[unitAt + 1].text == 'and' &&
    tokens[unitAt + 2].text == 'a' &&
    tokens[unitAt + 3].text == 'half';

bool _isJoined(List<_Token> tokens, int minuteAt, int first) =>
    first > minuteAt &&
    tokens
        .sublist(minuteAt + 1, first)
        .every((token) => token.text == ',' || token.text == 'and');

/// Đổi [from] giây thành [to] giây trong [text]. Chỉ đổi khi câu nói [from] giây
/// ở đúng một chỗ và viết bằng chữ số; "thirty seconds" hay "1 minute" thì giữ
/// nguyên, để giáo viên tự sửa theo cảnh báo của [hasUnclearSeconds].
String replaceSeconds(String text, int from, int to) {
  final old = _mentions(text).where((m) => m.seconds == from).toList();
  if (old case [(seconds: _, :final digits?, units: _)]) {
    return text.replaceRange(digits.start, digits.end, '$to');
  }
  return text;
}

int _countUnits(String text) => max(
  _anyUnit.allMatches(text).length,
  _anyUnit.allMatches(text.replaceAll(_invisible, '')).length,
);

/// [text] có nhắc tới thời gian mà không chắc là đúng [seconds] giây.
bool hasUnclearSeconds(String text, int seconds) {
  var confirmed = 0;
  for (final mention in _mentions(text)) {
    if (mention.seconds != seconds) return true;
    confirmed += mention.units;
  }
  return confirmed < _countUnits(text);
}
