/// Số thành chữ tiếng Anh, theo cách nói Anh-Anh ("one hundred and five").
library;

const _small = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
  'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = [
  '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', //
  'ninety',
];
const _scales = [
  (1000000000000, 'trillion'),
  (1000000000, 'billion'),
  (1000000, 'million'),
  (1000, 'thousand'),
];
const _irregularOrdinals = {
  'one': 'first', 'two': 'second', 'three': 'third', 'five': 'fifth', //
  'eight': 'eighth', 'nine': 'ninth', 'twelve': 'twelfth',
};

/// Số nguyên viết bằng [digits]; dài quá 15 chữ số thì đọc từng chữ số.
String cardinal(String digits) =>
    digits.length > 15 ? spellDigits(digits) : cardinalOf(int.parse(digits));

String cardinalOf(int n) {
  if (n < 20) return _small[n];
  if (n < 100) {
    return n % 10 == 0 ? _tens[n ~/ 10] : '${_tens[n ~/ 10]}-${_small[n % 10]}';
  }
  if (n < 1000) {
    final rest = n % 100;
    return '${_small[n ~/ 100]} hundred'
        '${rest == 0 ? '' : ' and ${cardinalOf(rest)}'}';
  }
  final parts = <String>[];
  var rest = n;
  for (final (size, name) in _scales) {
    if (rest < size) continue;
    parts.add('${cardinalOf(rest ~/ size)} $name');
    rest %= size;
  }
  if (rest > 0) parts.add('${rest < 100 ? 'and ' : ''}${cardinalOf(rest)}');
  return parts.join(' ');
}

String ordinalOf(int n) {
  final words = cardinalOf(n);
  final start = words.lastIndexOf(RegExp('[ -]')) + 1;
  final last = words.substring(start);
  final ordinal =
      _irregularOrdinals[last] ??
      (last.endsWith('y')
          ? '${last.substring(0, last.length - 1)}ieth'
          : '${last}th');
  return words.substring(0, start) + ordinal;
}

/// 1999 là "nineteen ninety-nine", 2005 là "two thousand and five".
String year(int n) {
  final rest = n % 100;
  if (n < 1100 || n > 2099 || n ~/ 10 == 200) return cardinalOf(n);
  final century = cardinalOf(n ~/ 100);
  if (rest == 0) return '$century hundred';
  return '$century ${rest < 10 ? 'oh ' : ''}${cardinalOf(rest)}';
}

/// Từng chữ số, dùng cho số điện thoại và mã. Số 0 đọc là "oh".
String spellDigits(String digits) => [
  for (final code in digits.codeUnits)
    code == 0x30 ? 'oh' : _small[code - 0x30],
].join(' ');

/// Số có thể kèm dấu phẩy ngăn hàng nghìn và phần thập phân.
String decimal(String number) {
  final parts = number.replaceAll(',', '').split('.');
  return [
    cardinal(parts.first),
    for (final part in parts.skip(1)) ...[
      'point',
      for (final code in part.codeUnits) _small[code - 0x30],
    ],
  ].join(' ');
}

/// "eighties"; [n] chia hết cho 10.
String decadeOf(int n) {
  final words = n > 99 ? year(n) : cardinalOf(n);
  return words.endsWith('y')
      ? '${words.substring(0, words.length - 1)}ies'
      : '${words}s';
}

/// "three quarters"; `null` khi không đọc thành phân số được.
String? fraction(int top, int bottom) {
  if (top < 1 || top >= bottom || bottom > 9) return null;
  final unit = switch (bottom) {
    2 => 'half',
    4 => 'quarter',
    _ => ordinalOf(bottom),
  };
  return '${cardinalOf(top)} $unit${top == 1 ? '' : 's'}';
}
