import 'package:xml/xml_events.dart';

/// Cách hiện một ô số. Excel lưu giờ và ngày thành số, nên "7:30" trong tệp là
/// 0.3125.
enum NumberFormat { general, percent, date, time, dateTime }

/// Dạng số của từng kiểu ô trong `styles.xml`.
List<NumberFormat> parseCellFormats(Iterable<XmlEvent> styles) {
  final custom = <String, String>{};
  final formats = <NumberFormat>[];
  var inCells = false;
  for (final event in styles) {
    switch (event) {
      case XmlStartElementEvent(localName: 'numFmt'):
        custom[event.getAttribute('numFmtId')!] = event.getAttribute(
          'formatCode',
        )!;
      case XmlStartElementEvent(localName: 'cellXfs', isSelfClosing: false):
        inCells = true;
      case XmlEndElementEvent(localName: 'cellXfs'):
        inCells = false;
      case XmlStartElementEvent(localName: 'xf') when inCells:
        final id = event.getAttribute('numFmtId') ?? '0';
        formats.add(
          custom[id] == null ? _builtIn(int.parse(id)) : _parse(custom[id]!),
        );
      default:
    }
  }
  return formats;
}

/// Các dạng có sẵn của Excel, theo mã.
NumberFormat _builtIn(int id) => switch (id) {
  9 || 10 => NumberFormat.percent,
  >= 14 && <= 17 => NumberFormat.date,
  >= 18 && <= 21 || >= 45 && <= 47 => NumberFormat.time,
  22 => NumberFormat.dateTime,
  _ => NumberFormat.general,
};

/// Chữ trong nháy, ký tự sau `\`, và `[Red]` hay `[$-409]` không phải mã; `[h]`
/// thì có.
final _literals = RegExp(r'"[^"]*"|\\.|\[(?!h+\]|m+\]|s+\])[^\]]*\]');

NumberFormat _parse(String code) {
  // Phần sau `;` dành cho số âm và số 0.
  final format = code.toLowerCase().replaceAll(_literals, '').split(';').first;
  final hasTime = format.contains(RegExp('[hs]'));
  final hasDate = format.contains(RegExp('[dy]'));
  if (hasTime && hasDate) return NumberFormat.dateTime;
  if (hasTime) return NumberFormat.time;
  if (hasDate || format.contains('mmm')) return NumberFormat.date;
  return format.contains('%') ? NumberFormat.percent : NumberFormat.general;
}

String formatNumber(double value, NumberFormat format) => switch (format) {
  NumberFormat.general => _plain(value),
  NumberFormat.percent => '${_plain(value * 100)}%',
  NumberFormat.date => _date(value),
  NumberFormat.time => _time(value),
  NumberFormat.dateTime => '${_date(value)} ${_time(value)}',
};

/// Excel hiện tối đa 15 chữ số nên 0.1 + 0.2 là 0.3.
String _plain(double value) {
  final rounded = double.parse(value.toStringAsPrecision(15));
  return rounded == rounded.truncateToDouble() && rounded.abs() < 1e15
      ? '${rounded.toInt()}'
      : '$rounded';
}

/// Ngày trước tháng, như cách đọc của `TextPrep`.
String _date(double value) {
  final day = DateTime.utc(1899, 12, 30).add(Duration(days: value.floor()));
  return '${day.day}/${day.month}/${day.year}';
}

String _time(double value) {
  final minutes = (value * Duration.minutesPerDay).round();
  final hour = minutes ~/ 60 % 24;
  return '$hour:${'${minutes % 60}'.padLeft(2, '0')}';
}
