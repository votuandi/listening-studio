import 'package:xml/xml.dart';

/// Số thứ tự của danh sách. Word không lưu số trong đoạn văn mà lưu mẫu ở
/// `numbering.xml`; số thật có khi đếm lần lượt các đoạn.
class DocxNumbering {
  DocxNumbering._(this._lists, this._styles);

  factory DocxNumbering.parse({String? numbering, String? styles}) {
    final templates = <String, _Template>{};
    final listStyles = <String, _Template>{};
    final elements = _children(numbering).toList();
    for (final element in elements) {
      if (element.localName != 'abstractNum') continue;
      final template = _Template(element);
      templates[element._attribute('abstractNumId') ?? ''] = template;
      if (element._value('styleLink') case final style?) {
        listStyles[style] = template;
      }
    }
    final lists = <int, _List>{};
    for (final element in elements) {
      if (element.localName != 'num') continue;
      final id = int.tryParse(element._attribute('numId') ?? '');
      final template = templates[element._value('abstractNumId')];
      if (id == null || template == null) continue;
      // Danh sách dùng List Style chỉ ghi tên style; các cấp và số đang đếm nằm
      // ở mẫu của style đó. Chỉ đi một bước nên không lặp vòng.
      lists[id] = _List(element, listStyles[template.listStyle] ?? template);
    }
    return DocxNumbering._(lists, {
      for (final element in _children(styles))
        if (element.localName == 'style')
          element._attribute('styleId') ?? '': _Style(element),
    });
  }

  final Map<int, _List> _lists;
  final Map<String, _Style> _styles;

  /// Số của đoạn kế tiếp, như `1.` hay `a.`. Rỗng khi đoạn không đánh số hoặc
  /// chỉ có dấu đầu dòng.
  String next({String? style, int? numId, int? level}) {
    var listId = numId;
    String? listStyle;
    if (listId == null) {
      final visited = <String>{};
      for (
        var id = style;
        // Tệp thật kế thừa vài bậc; giới hạn để style vòng tròn hay chuỗi rất
        // dài không làm chậm.
        id != null && visited.length < 20 && visited.add(id);
        id = _styles[id]?.parent
      ) {
        if (_styles[id] case _Style(numId: final inherited?, level: final l)) {
          listId = inherited;
          level ??= l;
          listStyle = id;
          break;
        }
      }
    }
    return _lists[listId]?.next(level, listStyle) ?? '';
  }

  static Iterable<XmlElement> _children(String? xml) =>
      xml == null ? const [] : XmlDocument.parse(xml).rootElement.childElements;
}

class _Style {
  _Style(XmlElement element)
    : parent = element._value('basedOn'),
      numId = _number(element, 'numId'),
      level = _number(element, 'ilvl');

  final String? parent;
  final int? numId;
  final int? level;

  static int? _number(XmlElement style, String name) =>
      int.tryParse(style._child('pPr')?._child('numPr')?._value(name) ?? '');
}

/// `abstractNum`: các danh sách dùng chung một mẫu thì đếm tiếp nhau.
class _Template {
  _Template(XmlElement element)
    : listStyle = element._value('numStyleLink'),
      levels = _readLevels(element);

  /// List Style chứa các cấp thật, nếu mẫu này chỉ trỏ tới đó.
  final String? listStyle;

  final Map<int, _Level> levels;
  final counters = <int, int>{};
}

class _List {
  _List(XmlElement element, this._template) : _levels = {..._template.levels} {
    for (final child in element.childElements) {
      final level = int.tryParse(child._attribute('ilvl') ?? '');
      if (child.localName != 'lvlOverride' || level == null) continue;
      _levels.addAll(_readLevels(child));
      final start = int.tryParse(child._value('startOverride') ?? '');
      if (start != null) _restarts[level] = start;
    }
  }

  final _Template _template;
  final Map<int, _Level> _levels;

  /// Các cấp đếm lại từ đầu khi danh sách này xuất hiện lần đầu.
  final _restarts = <int, int>{};

  String next(int? level, String? style) {
    final counters = _template.counters;
    level ??=
        _levels.entries
            .where((entry) => style != null && entry.value.style == style)
            .firstOrNull
            ?.key ??
        0;
    final current = _levels[level];
    if (current == null) return '';
    for (final MapEntry(:key, :value) in _restarts.entries) {
      counters[key] = value - 1;
    }
    _restarts.clear();
    counters
      ..[level] = (counters[level] ?? current.start - 1) + 1
      ..removeWhere(
        (other, _) =>
            other > level! && level < (_levels[other]?.restartAfter ?? other),
      );
    if (current.format == 'bullet') return '';
    return current.text.replaceAllMapped(_placeholder, (match) {
      final index = int.parse(match[1]!) - 1;
      final source = _levels[index];
      if (source == null) return '';
      return _format(counters[index] ?? source.start, source.format);
    }).trim();
  }

  static final _placeholder = RegExp('%([1-9])');
}

class _Level {
  _Level(XmlElement element)
    : start = int.tryParse(element._value('start') ?? '') ?? 1,
      format = element._value('numFmt') ?? 'decimal',
      restartAfter = int.tryParse(element._value('lvlRestart') ?? ''),
      style = element._value('pStyle'),
      text = _short(element._value('lvlText') ?? '');

  final int start;
  final String format;

  /// Chỉ đếm lại sau một mục thuộc chừng này cấp đầu tiên; 0 là không bao giờ,
  /// `null` là sau mục ở bất kỳ cấp nào cao hơn.
  final int? restartAfter;

  /// Style gắn với cấp này.
  final String? style;

  /// Mẫu như `%1.` hay `%1.%2`.
  final String text;

  /// Mẫu được chép vào từng đoạn, nên mẫu dài bất thường sẽ phình bộ nhớ.
  static String _short(String text) => text.length > 100 ? '' : text;
}

/// Word có 9 cấp, đánh số từ 0.
Map<int, _Level> _readLevels(XmlElement parent) => {
  for (final element in parent.childElements)
    if (element.localName == 'lvl')
      if (int.tryParse(element._attribute('ilvl') ?? '') case final level?
          when level >= 0 && level < 9)
        level: _Level(element),
};

/// Kiểu số khác (chữ số Ả Rập, chữ viết…) thì dùng số thường.
String _format(int number, String format) => switch (format) {
  'none' => '',
  'lowerLetter' => _letters(number).toLowerCase(),
  'upperLetter' => _letters(number),
  'lowerRoman' => _roman(number).toLowerCase(),
  'upperRoman' => _roman(number),
  'decimalZero' => '$number'.padLeft(2, '0'),
  _ => '$number',
};

/// A…Z, AA, BB… như Word.
String _letters(int number) {
  if (number < 1 || number > 26 * 5) return '$number';
  final letter = String.fromCharCode(0x41 + (number - 1) % 26);
  return letter * ((number - 1) ~/ 26 + 1);
}

String _roman(int number) {
  if (number < 1 || number > 3999) return '$number';
  final text = StringBuffer();
  var left = number;
  for (final (value, digits) in _romanDigits) {
    while (left >= value) {
      text.write(digits);
      left -= value;
    }
  }
  return text.toString();
}

const _romanDigits = [
  (1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), (100, 'C'), (90, 'XC'), //
  (50, 'L'), (40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I'),
];

extension on XmlElement {
  XmlElement? _child(String name) =>
      childElements.where((child) => child.localName == name).firstOrNull;

  String? _attribute(String name) => attributes
      .where((attribute) => attribute.localName == name)
      .firstOrNull
      ?.value;

  /// `w:val` của thẻ con [name].
  String? _value(String name) => _child(name)?._attribute('val');
}
