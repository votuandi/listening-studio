/// Đổi chữ giáo viên viết thành chữ để đọc: giờ, tiền, ngày, số, đơn vị, viết
/// tắt và ký hiệu.
library;

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'numbers.dart';
import 'split.dart';

/// Bản đọc của [text], đúng như những gì đưa vào TTS. Bản hiển thị vẫn là
/// [text]. Câu cách nhau một dấu cách, đoạn cách nhau một dòng trống.
///
/// Khi tạo âm thanh thì gọi cho từng câu của [splitSentences]. Tag trong bài
/// (US-27) phải được tách ra trước khi gọi.
String explain(String text) => [
  for (final paragraph in splitParagraphs(text))
    [
      for (final sentence in splitSentences(paragraph))
        if (_spoken(sentence) case final spoken when spoken.isNotEmpty) spoken,
    ].join(' '),
].where((paragraph) => paragraph.isNotEmpty).join('\n\n');

typedef _Rule = (RegExp, String Function(Match m));

String _spoken(String sentence) {
  var s = sentence;
  if (_notAscii.hasMatch(s)) s = _apply(unorm.nfc(s), _characters);
  s = s.replaceAll(_spaces, ' ').trim();
  if (_address.hasMatch(s)) s = _apply(s, _addresses);
  s = _apply(s, _abbreviations);
  if (_digit.hasMatch(s)) s = _apply(s, _numbers);
  if (_symbol.hasMatch(s)) s = _apply(s, _symbols);
  s = s
      .replaceAll(_spaces, ' ')
      .replaceAllMapped(_spaceBeforeMark, (m) => m[1]!)
      .replaceAll(_edgeCommas, '');
  return _readable.hasMatch(s) ? s : '';
}

String _apply(String text, List<_Rule> rules) {
  var s = text;
  for (final (pattern, replace) in rules) {
    s = s.replaceAllMapped(pattern, replace);
  }
  return s;
}

final _notAscii = RegExp(r'[^\x00-\x7F]');
final _spaces = RegExp(r'\s+');
final _digit = RegExp(r'\d');

/// Có ký tự mà [_symbols] xử lý.
final _symbol = RegExp(
  r"[^\p{L}\p{M}\p{N}\s.,;:!?'-]| -|- |--|^-",
  unicode: true,
);
final _readable = RegExp(r'[\p{L}\p{N}]|[^\x00-\x7F]', unicode: true);
final _spaceBeforeMark = RegExp(r',?\s+([,;:!?]|\.(?!\w))');
final _edgeCommas = RegExp(r'^[,\s]+|[,\s]+$');

final List<_Rule> _characters = [
  (RegExp('[\u00AD\u200B-\u200D\u2060\uFEFF]'), (_) => ''),
  (RegExp('[‘’ʼ′]'), (_) => "'"),
  (RegExp('[“”„«»″]'), (_) => '"'),
  (RegExp('…'), (_) => '...'),
  (RegExp('−'), (_) => '-'),
  (RegExp('[½¼¾⅓⅔]'), (m) => ' ${_vulgar[m[0]]}'),
  (RegExp(r'\s?[°º]\s?(?=[CF]\b)'), (_) => '°'),
];
const _vulgar = {'½': '1/2', '¼': '1/4', '¾': '3/4', '⅓': '1/3', '⅔': '2/3'};

// ---- Địa chỉ web và email

final _address = RegExp(r'@|\w\.\w|://');
final List<_Rule> _addresses = [
  (
    RegExp(
      r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+|'
      r'(?:https?://|www\.)[\w-]+(?:\.[\w-]+)*(?:/[\w/?=&%#-]*(?:\.\w+)*)*|'
      r'(?<![\w.@-])[a-z\d-]+(?:\.[a-z\d-]+)*'
      r'\.(?:com|org|net|edu|gov|info|vn|uk|au|io)\b(?:/[\w/?=&%#-]*(?:\.\w+)*)*',
    ),
    (m) => m[0]!
        .replaceFirst(RegExp('^https?://'), '')
        .replaceFirst(RegExp(r'/$'), '')
        .replaceAllMapped(
          RegExp(r'(?<=\.)(?:uk|vn|au|us|eu|tv)\b'),
          (m) => m[0]!.toUpperCase(),
        )
        .replaceAllMapped(
          RegExp(r'[^\p{L}\d]', unicode: true),
          (m) => ' ${_addressMarks[m[0]] ?? ''} ',
        ),
  ),
];
const _addressMarks = {
  '.': 'dot', '/': 'slash', '-': 'dash', '_': 'underscore', '@': 'at', //
  '?': 'question mark', '=': 'equals', '&': 'and', '%': 'percent',
  '#': 'hash', '+': 'plus',
};

// ---- Viết tắt

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', //
  'September', 'October', 'November', 'December',
];
const _weekdays = {
  'Mon': 'Monday', 'Tue': 'Tuesday', 'Tues': 'Tuesday', 'Wed': 'Wednesday', //
  'Thu': 'Thursday', 'Thur': 'Thursday', 'Thurs': 'Thursday', 'Fri': 'Friday',
  'Sat': 'Saturday', 'Sun': 'Sunday',
};

const _month =
    'January|February|March|April|May|June|July|August|September|October|'
    'November|December|Jan|Feb|Mar|Apr|Jun|Jul|Aug|Sept?|Oct|Nov|Dec';
const _weekday =
    '(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)days?|'
    'Mon|Tues?|Wed|Thu(?:rs?)?|Fri|Sat|Sun';

/// Các tên trong [names] nối bằng [separator], ví dụ "Mon.–Fri.".
RegExp _chain(String names, String separator) =>
    RegExp('\\b(?:$names)\\b(?:\\.?(?:$separator)(?:$names)\\b)+\\.?');

final _listWord = RegExp(r',|/|\s(?:to|until|till|and|or|&)\s');

/// Đọc một chuỗi thứ hoặc tháng: hai mục nối bằng gạch ngang là một khoảng, từ
/// ba mục trở lên là liệt kê.
String _readChain(Match m, String names, String Function(String) full) {
  final items = RegExp('\\b(?:$names)\\b').allMatches(m[0]!).toList();
  final isList = items.length > 2 && !m[0]!.contains(_listWord);
  final text = StringBuffer(full(items.first[0]!));
  for (var i = 1; i < items.length; i++) {
    final separator = m[0]!
        .substring(items[i - 1].end, items[i].start)
        .replaceFirst('.', '');
    text
      ..write(switch (separator.trim()) {
        '-' || '–' || '—' => isList ? ', ' : ' to ',
        '/' => ' or ',
        _ => separator,
      })
      ..write(full(items[i][0]!));
  }
  return _expand(m, text.toString());
}

final _onlyNames = RegExp(r'^(?:(?:Thu|Tue|and|or)\b[,\s]*)+\.?$');

String _fullMonth(String name) => _months[_monthNumber(name) - 1];

/// Viết tắt phải có dấu chấm mới được đổi.
const _dotted = {
  'e.g': 'for example', 'i.e': 'that is', 'cf': 'compare', //
  'approx': 'approximately',
  'Approx': 'Approximately',
  'Ph.D': 'PhD',
  'dept': 'department',
  'Dept': 'Department',
  'Ave': 'Avenue', 'Rd': 'Road', 'Inc': 'Incorporated', 'Co': 'Company',
  'Corp': 'Corporation', 'Jr': 'Junior', 'Sr': 'Senior', 'Mt': 'Mount',
  'tel': 'telephone', 'Tel': 'Telephone', 'ext': 'extension',
  'Ext': 'Extension', 'Rev': 'Reverend', 'Capt': 'Captain', 'Gen': 'General',
};

/// Viết tắt hay được viết không có dấu chấm.
const _titles = {
  'Mr': 'Mister', 'Mrs': 'Missus', 'Ms': 'Ms', 'Prof': 'Professor', //
  'Ltd': 'Limited', 'etc': 'et cetera', 'vs': 'versus',
};
const _references = {
  'no': 'number', 'nos': 'numbers', 'p': 'page', 'pp': 'pages', //
  'fig': 'figure', 'vol': 'volume', 'ch': 'chapter',
};

/// Dấu chấm của viết tắt cũng là dấu hết câu khi nó đứng cuối.
String _expand(Match m, String full) {
  final isLast = _sentenceEnd.matchAsPrefix(m.input, m.end) != null;
  return isLast && m[0]!.endsWith('.') ? '$full.' : full;
}

final _sentenceEnd = RegExp(r'''["')\]]*$''');
String _any(Iterable<String> words) => words.map(RegExp.escape).join('|');

final List<_Rule> _abbreviations = [
  (
    RegExp('\\b(${_any(_titles.keys)})\\b\\.?'),
    (m) => _expand(m, _titles[m[1]]!),
  ),
  (RegExp('\\b(${_any(_dotted.keys)})\\.'), (m) => _expand(m, _dotted[m[1]]!)),
  // "15 King St. Oxford" là Street, "near St. Paul's" là Saint.
  (
    RegExp(r'(\d\w*(?:\s[A-Z][a-z]+)+\s)St\b\.?'),
    (m) => _expand(m, '${m[1]}Street'),
  ),
  (RegExp(r'\bSt\b\.?(?=\s+[A-Z])'), (_) => 'Saint'),
  (RegExp(r'(?<=[A-Z][a-z]+\s)St\b\.?'), (m) => _expand(m, 'Street')),
  (RegExp(r'\bDr\b\.?(?=\s+\p{Lu})', unicode: true), (_) => 'Doctor'),
  (RegExp(r'(?<=[A-Z][a-z]+\s)Dr\b\.?'), (m) => _expand(m, 'Drive')),
  (RegExp(r'\bDr\b\.?'), (m) => _expand(m, 'Doctor')),
  (
    RegExp(
      '\\b(${_any(_references.keys)})\\.\\s?(?=\\d)',
      caseSensitive: false,
    ),
    (m) => '${_references[m[1]!.toLowerCase()]} ',
  ),
  (
    _chain(
      _weekday,
      r'\s?[-–/]\s?|—|,\s(?:and\s|or\s)?|\s(?:to|until|till|and|or|&)\s',
    ),
    // "Thu and Tue are my friends" là tên người.
    (m) => _onlyNames.hasMatch(m[0]!)
        ? m[0]!
        : _readChain(m, _weekday, (name) => _weekdays[name] ?? name),
  ),
  (
    _chain(_month, r'\s?[-–/]\s?|—|\s(?:to|until|till)\s'),
    (m) => _readChain(m, _month, _fullMonth),
  ),
  (RegExp('\\b($_month)(?= \\d{4}\\b)'), (m) => _fullMonth(m[1]!)),
  // "Sat", "Sun" là từ thường, "Tue", "Thu" là tên người Việt: chỉ đổi khi có
  // số theo sau hoặc giới từ đứng trước.
  (
    RegExp(
      r'\b(Mon|Tues|Wed|Thurs?|Fri)(?:\.|(?=\s\d))|'
      r'(?:(?<=\b(?:[Oo]n|[Ee]very|[Ee]ach|[Nn]ext|[Ll]ast|[Tt]his|[Bb]y|'
      r'[Uu]ntil|[Tt]ill|[Ff]rom)\s)'
      r'\b(Tue|Thu|Sat|Sun)\b\.?|'
      r'\b(Tue|Thu|Sat|Sun)(?:\.(?=,?\s\d)|'
      r'(?=:?\s\d{1,2}(?:[:.]\d\d|\s?[ap]\.?m\b|'
      '(?:st|nd|rd|th)?\\s(?:$_month)\\b))))',
    ),
    (m) => _expand(m, _weekdays[m[1] ?? m[2] ?? m[3]]!),
  ),
  // "Jan" cũng là tên người nên chỉ đổi khi chưa hết câu.
  (
    RegExp(r'\b(Jan(?=\.\s)|Feb|Mar|Apr|Jun|Jul|Aug|Sept?|Oct|Nov|Dec)\.'),
    (m) => _expand(m, _months[_monthNumber(m[1]!) - 1]),
  ),
  (
    RegExp(
      r'\b(World War|Chapter|Part|Unit|Act|Section|Volume|Phase|Stage|Book) '
      r'((?:X{0,2}(?:IX|IV|V?I{1,3}|V)|X{1,2})(?![\w'
      "'"
      r'])|I$)',
    ),
    (m) => m[2] == 'I' && m[1] != 'World War' && m.end < m.input.length
        ? m[0]!
        : '${m[1]} ${cardinalOf(_roman(m[2]!))}',
  ),
  (
    RegExp(
      r'\b(Elizabeth|Henry|George|Charles|Edward|Louis|William|James|Richard|'
      r'Paul|Catherine|Philip) ((?:X{0,2}(?:IX|IV|V?I{2,3}|VI?)|X{1,2}))\b',
    ),
    (m) => '${m[1]} the ${ordinalOf(_roman(m[2]!))}',
  ),
  (RegExp(r"'n'"), (_) => ' and '),
  (RegExp(r'\b[Ww]i-?[Ff]i\b'), (_) => 'wifi'),
  (RegExp(r'\b([Ee])-mail'), (m) => '${m[1]}mail'),
];

int _monthNumber(String name) =>
    1 + _months.indexWhere((month) => month.startsWith(name.substring(0, 3)));

int _roman(String text) {
  const values = {'I': 1, 'V': 5, 'X': 10};
  var sum = 0;
  for (var i = 0; i < text.length; i++) {
    final value = values[text[i]]!;
    final next = i + 1 < text.length ? values[text[i + 1]]! : 0;
    sum += value < next ? -value : value;
  }
  return sum;
}

// ---- Số

const _number = r'(?:\d{1,3}(?:,\d{3})+(?!\d)|\d+)(?:\.\d+)?';
const _scale = 'hundred|thousand|million|billion|trillion';
const _scaleLetters = {'k': 'thousand', 'm': 'million', 'bn': 'billion'};

const _currencies = {
  '£': ('pound', 'pounds', 'pence'),
  r'$': ('dollar', 'dollars', 'cents'),
  '€': ('euro', 'euros', 'cents'),
  '¥': ('yen', 'yen', ''),
  '₫': ('dong', 'dong', ''),
  'đ': ('dong', 'dong', ''),
  'VND': ('dong', 'dong', ''),
  'VNĐ': ('dong', 'dong', ''),
  'USD': ('dollar', 'dollars', 'cents'),
  'GBP': ('pound', 'pounds', 'pence'),
  'EUR': ('euro', 'euros', 'cents'),
};

const _units = {
  'km/h': ('kilometre per hour', 'kilometres per hour'),
  'kph': ('kilometre per hour', 'kilometres per hour'),
  'mph': ('mile per hour', 'miles per hour'),
  'm/s': ('metre per second', 'metres per second'),
  'km²': ('square kilometre', 'square kilometres'),
  'km2': ('square kilometre', 'square kilometres'),
  'm²': ('square metre', 'square metres'),
  'm2': ('square metre', 'square metres'),
  'cm²': ('square centimetre', 'square centimetres'),
  'm³': ('cubic metre', 'cubic metres'),
  'km': ('kilometre', 'kilometres'),
  'cm': ('centimetre', 'centimetres'),
  'mm': ('millimetre', 'millimetres'),
  'm': ('metre', 'metres'),
  'kg': ('kilogram', 'kilograms'),
  'mg': ('milligram', 'milligrams'),
  'g': ('gram', 'grams'),
  'ml': ('millilitre', 'millilitres'),
  'mL': ('millilitre', 'millilitres'),
  'l': ('litre', 'litres'),
  'L': ('litre', 'litres'),
  'ft': ('foot', 'feet'),
  'lbs': ('pound', 'pounds'),
  'lb': ('pound', 'pounds'),
  'oz': ('ounce', 'ounces'),
  'hrs': ('hour', 'hours'),
  'hr': ('hour', 'hours'),
  'h': ('hour', 'hours'),
  'mins': ('minute', 'minutes'),
  'min': ('minute', 'minutes'),
  'secs': ('second', 'seconds'),
  'sec': ('second', 'seconds'),
  'yrs': ('year', 'years'),
  'KB': ('kilobyte', 'kilobytes'),
  'MB': ('megabyte', 'megabytes'),
  'GB': ('gigabyte', 'gigabytes'),
  'TB': ('terabyte', 'terabytes'),
  'kW': ('kilowatt', 'kilowatts'),
  'Hz': ('hertz', 'hertz'),
  '°C': ('degree Celsius', 'degrees Celsius'),
  '°F': ('degree Fahrenheit', 'degrees Fahrenheit'),
  '°': ('degree', 'degrees'),
  '%': ('percent', 'percent'),
};

String _groups(String text) => [
  for (final group in RegExp(r'\d+').allMatches(text)) spellDigits(group[0]!),
].join(', ');

int _digitCount(String text) => text.replaceAll(RegExp(r'\D'), '').length;

String _dayOfMonth(int day, int month, [String? year]) =>
    'the ${ordinalOf(day)} of ${_months[month - 1]}'
    '${year == null ? '' : ' ${_yearOf(year)}'}';

/// Năm hai chữ số: 23 là 2023, 85 là 1985.
String _yearOf(String text) {
  final n = int.parse(text);
  return year(text.length > 2 ? n : (n < 50 ? 2000 + n : 1900 + n));
}

/// Ngày trước tháng như ở Anh và Việt Nam, trừ khi chỉ đọc được kiểu Mỹ.
String? _date(int first, int second, String? year) {
  final (day, month) = second > 12 ? (second, first) : (first, second);
  if (day < 1 || day > 31 || month < 1 || month > 12) return null;
  return _dayOfMonth(day, month, year);
}

String _money(String symbol, String number, String? scale, String? noun) {
  final (one, many, small) = _currencies[symbol]!;
  if (scale != null) {
    return '${decimal(number)} ${_scaleLetters[scale] ?? scale} $many';
  }
  final parts = number.replaceAll(',', '').split('.');
  final whole = parts.first;
  final part = parts.length > 1 ? parts[1] : '';
  final isOne = BigInt.parse(whole) == BigInt.one;
  if (part.length == 2 && small.isNotEmpty) {
    final rest = int.parse(part);
    if (BigInt.parse(whole) == BigInt.zero && rest > 0) {
      return '${cardinalOf(rest)} ${_smallCoin(rest, small)}';
    }
    if (rest > 0) {
      final amount = '${cardinal(whole)} ${isOne ? one : many}';
      // "seven pounds five" dễ nghe nhầm thành 7,50.
      return rest < 10
          ? '$amount and ${cardinalOf(rest)} ${_smallCoin(rest, small)}'
          : '$amount ${cardinalOf(rest)}';
    }
  } else if (part.isNotEmpty) {
    return '${decimal(number)} $many';
  }
  return '${cardinal(whole)} ${isOne || noun != null ? one : many}'
      '${noun == null ? '' : ' $noun'}';
}

String _smallCoin(int count, String many) =>
    count > 1 ? many : (many == 'pence' ? 'penny' : 'cent');

String _time(int hour, int minute, String? period) {
  final minutes = switch (minute) {
    0 when period != null => '',
    0 when hour >= 1 && hour <= 12 => " o'clock",
    0 => ' hundred',
    < 10 => ' oh ${cardinalOf(minute)}',
    _ => ' ${cardinalOf(minute)}',
  };
  return '${cardinalOf(hour)}$minutes'
      '${period == null ? '' : ' ${period.toLowerCase()}.m.'}';
}

/// "Tháng ngày" không có năm. "In May 20 students came" thì số không phải ngày.
bool _isMonthDay(Match m) {
  final before = m.input.substring(0, m.start);
  final after = m.input.substring(m.end);
  return _onDay.hasMatch(before) ||
      _afterDay.hasMatch(after) ||
      _byDay.hasMatch(before) && !_countedNoun.hasMatch(after) ||
      !_inMonth.hasMatch(before) && _clauseAfterDay.hasMatch(after);
}

final _onDay = RegExp(r'(?:\bon\s|day,?\s)$', caseSensitive: false);
final _byDay = RegExp(
  r'\b(?:by|until|till|before|after|since|from)\s$',
  caseSensitive: false,
);
final _inMonth = RegExp(
  r'\b(?:in|during|since|by|last|this|next|every)\s$',
  caseSensitive: false,
);
final _afterDay = RegExp(
  r'''^(?:\s?[,;!?)"]|\.(?!\d)|$|\s(?:at|is|was|will|and|or|to|in|from|for|'''
  r'this|next|last|until)\b)',
);
final _clauseAfterDay = RegExp(
  r'^\s(?:with|by|on|because|when|if|after|before|as|then|since|but|so|I|we|'
  r'you|he|she|it|they|the|a|an|my|your|his|her|our|their|there)\b',
);

/// "20 students", "3 new shops", "5 people".
final _countedNoun = RegExp(
  r'^\s(?:\p{Ll}+\s)?(?:people|children|men|women|\p{Ll}{2,}[^s\P{Ll}]s)\b',
  unicode: true,
);

/// Dấu nháy ở [index] nằm trong một cặp nháy đơn đã mở, nên nó đóng ngoặc
/// ("Press '0'") chứ không phải ký hiệu feet.
bool _closesQuote(String text, int index) {
  var isOpen = false;
  for (var i = text.indexOf("'"); i >= 0 && i < index;) {
    final next = text.substring(i + 1);
    if (_quoteBefore.hasMatch(text.substring(0, i))) {
      if (!_leadingApostrophe.hasMatch(next)) isOpen = true;
    } else if (!_wordStart.hasMatch(next)) {
      isOpen = false;
    }
    i = text.indexOf("'", i + 1);
  }
  return isOpen;
}

final _quoteBefore = RegExp(r'(?:^|[\s("\[–—-])$');
final _leadingApostrophe = RegExp(r"^(?:\s|$|\d0s\b|n')");
final _wordStart = RegExp(r'^[\p{L}\d]', unicode: true);

// "7.30" là giờ hay số thập phân tuỳ vào chữ xung quanh.
const _dotTime = r'(?:[01]\d|2[0-3]|[1-9])\.[0-5]\d';
final _dotTimePattern = RegExp(
  '(?<![\\d:.,£\$€¥])($_dotTime)(?!\\d|[.,:/]\\d|\\s?[apAP]\\.?\\s?[mM]\\b)',
);
final _moment = RegExp(
  r'\b(?:at|until|till|before|after|since|time is)\s'
  r'(?:(?:about|around|exactly|just|approximately|nearly|now)\s)?$',
  caseSensitive: false,
);
final _maybeMoment = RegExp(
  r'(?:\b(?:from|to|by|between|around)\s|day,?\s)$',
  caseSensitive: false,
);
final _timePairBefore = RegExp(
  '(?<![\\d:.,£\$€¥])(?:$_dotTime|1\\d|2[0-4]|[1-9])(?:\\s?[ap]\\.?m\\b\\.?)? to \$',
);
final _timePairAfter = RegExp(
  '^ to (?:$_dotTime|1\\d|2[0-4]|[1-9])(?!\\d|[.,:/]\\d)',
);
final _timeListBefore = RegExp(
  '(?<![\\d:.,£\$€¥])($_dotTime)(,\\s(?:and\\s|or\\s)?|\\s(?:and|or)\\s)\$',
);
final _scheduled = RegExp(
  r'^\s(?:train|bus|flight|ferry|boat|coach|tram|show|class|lesson|news|film|'
  r'performance|appointment|meeting|session|service)\b',
);
final _moneyBefore = RegExp(r'[£$€¥]\s?[\d.,]+\w* (?:to|and|or) $');

/// Có đơn vị ngay sau số, hoặc sau số thứ hai của khoảng: "7.30 to 8.15 kg".
final _measured = RegExp(
  '^(?: (?:to|and|or) [\\d.,]*\\d)?'
  r'\s?(?:[%°£$€¥₫đ]|(?:'
  '${_any(_units.keys.where((unit) => RegExp(r'^\w+$').hasMatch(unit)))}|'
  '$_scale|VND|USD|GBP|EUR|per cent|percent|times|points?|degrees?|pounds?|'
  r'dollars?|euros?|pence|(?:kilo|centi|milli)?met(?:re|er)s?|miles?|feet|foot|'
  r'inch(?:es)?|(?:kilo|milli)?grams?|kilos?|tonn?e?s?|(?:milli)?lit(?:re|er)s?|'
  r'seconds?|minutes?|hours?|days?|weeks?|months?|years?)\b)',
);
final _statistic = RegExp(
  r'\b(?:averages?|ratio|rates?|GPA|magnitude|index|versions?)\b|=',
  caseSensitive: false,
);
final _change = RegExp(
  r'\b(?:rose|rises?|risen|rising|increas\w+|decreas\w+|fell|falls|fallen|'
  r'dropp\w+|drops|grew|grows|grown|scored?|scores|multipl\w+|divided)\b',
  caseSensitive: false,
);

/// Số có dấu chấm ở [start]..[end] là giờ kiểu Anh: "at 7.30", "8.30 to 17.00".
bool _isDotTime(String text, int start, int end) {
  final before = text.substring(0, start);
  final after = text.substring(end);
  if (_measured.hasMatch(after) ||
      _moneyBefore.hasMatch(before) ||
      _statistic.hasMatch(before)) {
    return false;
  }
  if (_moment.hasMatch(before) || _scheduled.hasMatch(after)) return true;
  if (_timeListBefore.firstMatch(before) case final previous?) {
    return _isDotTime(
      text,
      previous.start,
      previous.start + previous[1]!.length,
    );
  }
  // Còn lại dễ nhầm với số đo, nên chỉ nhận phút chẵn năm.
  if (!'05'.contains(text[end - 1]) || _change.hasMatch(before)) return false;
  return _maybeMoment.hasMatch(before) ||
      _timePairBefore.hasMatch(before) ||
      _timePairAfter.hasMatch(after);
}

const _period = r'\s?([ap])(?:m\b|\.\s?m\b)\.?';

/// Thứ tự quan trọng: dạng dài và chắc chắn trước, số trơn sau cùng.
final List<_Rule> _numbers = [
  // Số điện thoại, số thẻ.
  (
    RegExp(
      r'(?<![\d.,£$€/:-])(?:1[ -])?(?:\(\d{3}\)\s?|\d{3}[ -])\d{3}[ -]\d{4}'
      r'(?![\d/:-]|[.,]\d)',
    ),
    (m) => _groups(m[0]!),
  ),
  (
    RegExp(r'(?<![\d.,£$€/:-])\d{4}(?: \d{4}){3}(?![\d/:-]|[.,]\d)'),
    (m) => _groups(m[0]!),
  ),
  (RegExp(r'\((0\d{1,4})\)\s?'), (m) => '${m[1]} '),
  (RegExp(r'\+\d[\d .-]{6,}\d'), (m) => 'plus ${_groups(m[0]!)}'),
  (
    RegExp(r'(?<![\d.,£$€/:-])0\d{1,4}(?:[ .-]\d{2,6}){1,4}(?![\d/:]|[.,]\d)'),
    (m) => _digitCount(m[0]!) < 7 || _looksLikeDate.hasMatch(m[0]!)
        ? m[0]!
        : _groups(m[0]!),
  ),
  (
    RegExp(r'(?<![\d.,£$€/:-])\d{3}([ -])\d{3}\1\d{3,4}(?![\d/:-]|[.,]\d)'),
    (m) => _groups(m[0]!),
  ),
  (
    RegExp(r'(?<![\d.,£$€/:-])\d{3}-(\d{4})(?![\d/:-]|[.,]\d)'),
    // "100-1000" là một khoảng.
    (m) => m[1]!.endsWith('00') ? m[0]! : _groups(m[0]!),
  ),

  (
    RegExp(r'(?<![\d.,£$€/:-])\d{3} \d{4}(?![\d/:-]|[.,]\d)'),
    (m) => _groups(m[0]!),
  ),

  // Ngày.
  (
    RegExp(
      '((?:$_month)(?: \\d{4})?|(?:$_month) \\d{1,2})\\s?[-–]\\s?'
      '(?=\\d{1,2}(?:st|nd|rd|th)? (?:$_month)\\b|(?:$_month) \\d)',
    ),
    (m) => '${m[1]} to ',
  ),
  (
    RegExp(r'(?<![\d/.–-])(\d{4})[-–](\d\d)[-–](\d\d)(?![\d/–-])'),
    (m) => _date(int.parse(m[3]!), int.parse(m[2]!), m[1]) ?? m[0]!,
  ),
  (
    RegExp(
      r'(?:\bthe\s)?(?<![\d/.–-])(\d{1,2})([/.–-])(\d{1,2})\2(\d{4}|\d\d)(?![\d/–-]|[.,]\d)',
    ),
    (m) => m[4]!.length == 2 && m[2] != '/'
        ? m[0]!
        : _date(int.parse(m[1]!), int.parse(m[3]!), m[4]) ?? m[0]!,
  ),
  (
    RegExp(
      r'\b(?:([Tt]he)\s)?(\d{1,2})(?:st|nd|rd|th)?'
      r'(?:\s?[-–]\s?(\d{1,2})(?:st|nd|rd|th)?)?'
      '\\s(?:of\\s)?($_month)\\b(?:,?\\s(\\d{4})\\b(?![:.,]\\d))?',
    ),
    (m) {
      final day = int.parse(m[2]!);
      final last = m[3] == null ? day : int.parse(m[3]!);
      if (day < 1 || day > 31 || last < 1 || last > 31) return m[0]!;
      return '${m[1] ?? 'the'} ${ordinalOf(day)}'
          '${m[3] == null ? '' : ' to the ${ordinalOf(last)}'}'
          ' of ${_months[_monthNumber(m[4]!) - 1]}'
          '${m[5] == null ? '' : ' ${_yearOf(m[5]!)}'}';
    },
  ),
  (
    RegExp(
      '\\b($_month) (\\d{1,2})(?:st|nd|rd|th)?'
      r'(?:\s?[-–]\s?(\d{1,2})(?:st|nd|rd|th)?)?\b(?![:/%–-]|[.,]\d)'
      r'(?:(,)?\s(\d{4})\b(?![:.,]\d))?',
    ),
    (m) {
      final day = int.parse(m[2]!);
      final last = m[3] == null ? day : int.parse(m[3]!);
      if (day < 1 || day > 31 || last < day || last > 31) return m[0]!;
      if (m[5] == null && !_isMonthDay(m)) return m[0]!;
      return '${_fullMonth(m[1]!)} ${ordinalOf(day)}'
          '${m[3] == null ? '' : ' to ${ordinalOf(last)}'}'
          '${m[5] == null ? '' : '${m[4] ?? ''} ${_yearOf(m[5]!)}'}';
    },
  ),

  // Mã có từ ba nhóm số: "20-45-78". Hai nhóm là khoảng.
  (
    RegExp(
      r'(?:(?<=\p{L})-)?(?<![\d.,£$€/:]|\d[-–])\d{1,6}(?:[-–]\d{1,6}){2,}'
      r'(?!\d|[-–/:]\d|[.,]\d)(?=(\p{L}?))',
      unicode: true,
    ),
    (m) =>
        '${m[0]!.startsWith('-') ? ' ' : ''}${_groups(m[0]!)}'
        '${m[1]!.isEmpty ? '' : ' '}',
  ),

  // Khoảng: "10–15", "7am-10am", "£40-£60".
  (
    RegExp(
      '(\\d(?:\\s?(?:[ap]\\.?m\\b\\.?|k|bn|${_any(_units.keys)}))?)'
      r'\s?[-–—]\s?(?=[£$€]?\d|noon\b|midday\b|midnight\b)',
      caseSensitive: false,
    ),
    (m) => '${m[1]} ${m.input.contains('=') ? 'minus' : 'to'} ',
  ),

  // Giờ.
  (
    RegExp(r'(?<![\d.,])(\d{1,2})\s?h(?:rs?)?\s?(\d{1,2})\s?m(?:ins?)?\b'),
    (m) =>
        '${cardinal(m[1]!)} ${m[1] == '1' ? 'hour' : 'hours'} '
        '${cardinal(m[2]!)} ${m[2] == '1' ? 'minute' : 'minutes'}',
  ),
  (
    RegExp(
      r"(?<![\d:.,])([01]?\d|2[0-4]):([0-5]\d)(?![\d:]|[.,]\d)(?:\s?o'clock)?"
      '(?:$_period)?',
      caseSensitive: false,
    ),
    (m) => _time(int.parse(m[1]!), int.parse(m[2]!), m[3]),
  ),
  (
    _dotTimePattern,
    (m) {
      if (!_isDotTime(m.input, m.start, m.end)) return m[0]!;
      final [hour, minute] = m[1]!.split('.');
      return _time(int.parse(hour), int.parse(minute), null);
    },
  ),
  (
    RegExp(
      '(?<![\\d:.,])(1[0-2]|0?[1-9])(?:\\.([0-5]\\d))?$_period',
      caseSensitive: false,
    ),
    (m) => _time(int.parse(m[1]!), int.parse(m[2] ?? '0'), m[3]),
  ),

  // Tiền.
  (
    RegExp(r'(\d{1,3}(?:\.\d{3})+)(?=\s?(?:₫|đ|VND|VNĐ))'),
    (m) => m[1]!.replaceAll('.', ''),
  ),
  (
    RegExp(
      r'(?:\b(?:US|AU|NZ|HK|A|C|S))?([£$€¥₫])\s?('
      '$_number)(?:\\s?($_scale)\\b|(k|m|bn)\\b)?(?:[ -](note|bill|coin)\\b)?',
    ),
    (m) => _money(m[1]!, m[2]!, m[3] ?? m[4], m[5]),
  ),
  (
    RegExp(
      '($_number)(?:\\s($_scale))?\\s?(₫|đ|VND|VNĐ|USD|GBP|EUR)(?!\\p{L})',
      unicode: true,
    ),
    (m) => _money(m[3]!, m[1]!, m[2], null),
  ),
  (
    RegExp(r'(?<![\d.,])(\d{1,2})p\b'),
    (m) => '${cardinal(m[1]!)} ${m[1] == '1' ? 'penny' : 'pence'}',
  ),

  // Chiều cao 5'6".
  (
    RegExp(r'''(?<![\d.,])(\d)'(?:\s?(\d{1,2})"|(\d{1,2})\b)?(?![\w'])'''),
    (m) {
      final inches = m[2] ?? m[3];
      if (inches == null && _closesQuote(m.input, m.start + 1)) return m[0]!;
      return '${cardinal(m[1]!)} ${m[1] == '1' ? 'foot' : 'feet'}'
          '${inches == null ? '' : ' ${cardinal(inches)}'}';
    },
  ),

  // Dấu âm, đơn vị.
  (RegExp(r'(?<=^|[\s("])-(?=\d)'), (_) => 'minus '),
  (
    RegExp(
      '(?<![\\d.,\\p{L}])($_number)([ -])?(${_any(_units.keys)})(?![\\p{L}\\d²³/])'
      // "5 min. walk"
      r'(?:\.(?=\s\p{Ll}))?',
      unicode: true,
    ),
    (m) {
      final (one, many) = _units[m[3]]!;
      return '${decimal(m[1]!)} ${m[1] == '1' || m[2] == '-' ? one : many}';
    },
  ),

  // Số thứ tự, thập niên.
  (
    RegExp(r'\b(\d{1,3}(?:,\d{3})+|\d{1,15})(?:st|nd|rd|th)\b'),
    (m) => ordinalOf(int.parse(m[1]!.replaceAll(',', ''))),
  ),
  (
    RegExp(r"(?<![\d.,])'?([12]\d\d0|[2-9]0)'?s\b"),
    (m) => decadeOf(int.parse(m[1]!)),
  ),

  // Phân số, tỉ số.
  (RegExp(r'(?<![\d/])24/7(?![\d/])'), (_) => 'twenty-four seven'),
  (RegExp(r'(?<![\d/])50/50(?![\d/])'), (_) => 'fifty-fifty'),
  (
    RegExp(r'(?<![\d/.,])(\d+\.\d+)/(\d+)(?![\d/]|[.,]\d)'),
    (m) => '${m[1]} out of ${m[2]}',
  ),
  (
    RegExp(r'(?<![\d/.,])(?:(\d+)\s)?(\d{1,4})/(\d{1,4})(?![\d/]|[.,]\d)'),
    (m) {
      final top = int.parse(m[2]!);
      final bottom = int.parse(m[3]!);
      if (fraction(top, bottom) case final words?) {
        if (m[1] == null) return words;
        return '${cardinal(m[1]!)} and '
            '${words.replaceFirst(RegExp('^one (?=half|quarter)'), 'a ')}';
      }
      final start = m[1] == null ? '' : '${m[1]} ';
      if (top > 1900 && top < 2100 && bottom < 100) return '$start$top $bottom';
      if (top > 12 && top <= 31 && bottom >= 1 && bottom <= 12) {
        return '$start${_dayOfMonth(top, bottom)}';
      }
      return '$start$top ${top <= bottom ? 'out of' : 'slash'} $bottom';
    },
  ),
  (RegExp(r'(?<![\d:])(\d+):(\d+)(?![\d:])'), (m) => '${m[1]} to ${m[2]}'),
  (RegExp(r'(?<=\d):(?=\d)'), (_) => ', '),

  // Phép tính, kích thước.
  (
    RegExp(r'(?<=\d)\s?[x×]\s?(?=\d)'),
    (m) => m.input.contains('=') ? ' times ' : ' by ',
  ),
  (RegExp(r'(?<=\d)\s?[÷]\s?(?=\d)'), (_) => ' divided by '),
  (RegExp(r'#\s?(?=\d)'), (_) => 'number '),
  (RegExp(r'~\s?(?=\d)'), (_) => 'about '),

  // Mã: "BA256" đọc từng số, "C3" và "COVID-19" đọc như số thường. "A4" giữ gạch
  // nối để G2P biết A là chữ cái, không phải mạo từ.
  (
    RegExp(r'''(?<![^\s("'])A-?(\d+)(?![\d,.]*\d)'''),
    (m) => 'A-${m[1]!.length > 2 ? spellDigits(m[1]!) : cardinal(m[1]!)}',
  ),
  (
    RegExp(r'(?<=\p{L})(\d{3,})(?![\d,.]*\d)', unicode: true),
    (m) => ' ${spellDigits(m[1]!)}',
  ),
  (RegExp(r'(?<=\p{L})-?(?=\d)', unicode: true), (_) => ' '),
  (
    RegExp(r'(?<=\d)-?(\p{L})(?!\p{L})', unicode: true),
    (m) => ' ${m[1]!.toUpperCase()}',
  ),
  (RegExp(r'(?<=\d)-?(?=\p{L})', unicode: true), (_) => ' '),

  // Số trơn.
  (RegExp(r'(?<![\d.])\d+(?:\.\d+){2,}'), (m) => decimal(m[0]!)),
  (
    RegExp(r'(?<![\d.,])0\d+(?![\d]|[.,]\d)|(?<![\d.,])\d{7,}(?![\d]|[.,]\d)'),
    (m) => spellDigits(m[0]!),
  ),
  (RegExp(r'(?<![\d.,])\d{4}(?![\d]|[.,]\d)'), (m) => year(int.parse(m[0]!))),
  (RegExp(_number), (m) => decimal(m[0]!)),
  (
    RegExp(
      r'(?<=^|\s)\.(?=(?:zero|one|two|three|four|five|six|seven|eight|nine)\b)',
    ),
    (_) => 'point ',
  ),
];
final _looksLikeDate = RegExp(r'^\d\d([.-])\d\d\1\d{4}$');

// ---- Ký hiệu còn lại

final List<_Rule> _symbols = [
  (RegExp('and/or'), (_) => 'and or'),
  (RegExp(r'(?<=\p{L})/(?=\p{L})', unicode: true), (_) => ' or '),
  (RegExp(r'[&@+=%°£$€¥₫÷×<>]'), (m) => ' ${_symbolWords[m[0]]} '),
  (RegExp(r'#(?=\p{L})', unicode: true), (_) => 'hashtag '),
  // Gạch ngang là một chỗ ngắt hơi, trừ gạch nối trong từ.
  (RegExp(r'^-+\s*|\s+-+(?=\s|$)|-{2,}|\s*[–—]+\s*'), (_) => ', '),
  (RegExp(r'\s*\|\s*'), (_) => ', '),
  // Ký hiệu trang trí: gạch chân chỗ trống, dấu đầu dòng, in đậm kiểu Markdown.
  (RegExp(r'[*_~^`\\/#•·●○▪■□►–†‡™®©¶§]'), (_) => ' '),
  (RegExp(r'(?:,\s*){2,}'), (_) => ', '),
];
const _symbolWords = {
  '&': 'and', '@': 'at', '+': 'plus', '=': 'equals', '%': 'percent', //
  '°': 'degrees', '£': 'pounds', r'$': 'dollars', '€': 'euros', '¥': 'yen',
  '₫': 'dong', '÷': 'divided by', '×': 'times', '<': 'less than',
  '>': 'greater than',
};
