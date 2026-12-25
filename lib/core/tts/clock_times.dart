/// Đổi giờ dạng "7:45" thành chữ để engine đọc được.
///
/// Bản tạm cho ô "Câu thử" (US-09), chỉ xử lý giờ. US-16 thay bằng `TextPrep`
/// trong `packages/text_prep`, đọc cả số, tiền, ngày và viết tắt.
String spokenClockTimes(String text) => text.replaceAllMapped(
  _time,
  (m) => _spoken(int.parse(m[1]!), int.parse(m[2]!), m[3]?.toLowerCase()),
);

/// Không khớp tỉ số "3:75", giờ có giây "7:45:10" hay số dài hơn.
final _time = RegExp(
  r'(?<![\d:.,])([01]?\d|2[0-3]):([0-5]\d)(?![\d:]|[.,]\d)'
  r'(?:\s*([ap])\.?m\b)?',
  caseSensitive: false,
);

String _spoken(int hour, int minute, String? period) {
  final minutes = switch (minute) {
    0 when period != null => '',
    0 when hour >= 1 && hour <= 12 => " o'clock",
    0 => ' hundred',
    < 10 => ' oh ${_number(minute)}',
    _ => ' ${_number(minute)}',
  };
  return '${_number(hour)}$minutes${period == null ? '' : ' $period.m'}';
}

String _number(int n) => n < 20
    ? _small[n]
    : [_tens[n ~/ 10 - 2], if (n % 10 > 0) _small[n % 10]].join('-');

const _small = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
  'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = ['twenty', 'thirty', 'forty', 'fifty'];
