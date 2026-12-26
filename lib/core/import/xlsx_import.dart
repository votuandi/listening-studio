import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:xml/xml_events.dart';

import '../../domain/dialogue_import.dart';
import 'import_file.dart';
import 'office_file.dart';
import 'sheet_builder.dart';
import 'xlsx_number_format.dart';

/// Kích thước tối đa sau giải nén của các phần cần đọc cộng lại, chặn zip bomb.
const maxXlsxPartBytes = 32 * 1024 * 1024;

const _workbookPath = 'xl/workbook.xml';

/// Tệp Office có phần chính của Excel, dùng khi tên tệp không có đuôi.
bool isXlsx(Uint8List bytes) {
  var found = false;
  readZipParts(bytes, (name) {
    found |= name == _workbookPath;
    return null;
  });
  return found;
}

/// Hai cột đầu của mọi sheet đang hiện và có chữ, theo thứ tự trong Excel. Ô có
/// công thức lấy kết quả đã lưu trong tệp.
///
/// Ném [ImportException] khi tệp đặt mật khẩu, là .xls cũ, hoặc không đọc được.
List<ImportSheet> parseXlsx(Uint8List bytes) => parseOffice(bytes, () {
  final book = _read(bytes, const {
    _workbookPath,
    'xl/_rels/workbook.xml.rels',
  });
  final targets = _targets(book['xl/_rels/workbook.xml.rels']!);
  final sheets = [
    for (final event in _elements(book[_workbookPath]!, 'sheet'))
      if ((event.attribute('state') ?? 'visible') == 'visible')
        (
          name: event.attribute('name')!,
          target: targets[event.attribute('id')],
        ),
  ];
  final stringsPath = _only(targets, 'sharedStrings');
  final stylesPath = _only(targets, 'styles');
  final parts = _read(bytes, {
    ?stringsPath,
    ?stylesPath,
    for (final sheet in sheets)
      if (sheet.target case final target? when target.type == 'worksheet')
        target.path,
  });
  final strings = switch (parts[stringsPath]) {
    final xml? => _sharedStrings(xml),
    null => const <String>[],
  };
  final formats = switch (parts[stylesPath]) {
    final xml? => parseCellFormats(officeXmlEvents(xml)),
    null => const <NumberFormat>[],
  };
  return [
    for (final (:name, :target) in sheets)
      if (target != null && target.type == 'worksheet')
        ?_readSheet(name, parts[target.path]!, strings, formats),
  ];
});

Map<String, String> _read(Uint8List bytes, Set<String> paths) {
  final parts = readZipParts(
    bytes,
    (name) => paths.contains(name) ? maxXlsxPartBytes : null,
    maxTotal: maxXlsxPartBytes,
  );
  if (parts.length < paths.length) {
    throw const ImportException(ImportFailure.unreadable);
  }
  return parts;
}

/// [type] là phần cuối của kiểu quan hệ, giống nhau ở cả hai biến thể OOXML.
typedef _Target = ({String type, String path});

Map<String, _Target> _targets(String xml) => {
  for (final event in _elements(xml, 'Relationship'))
    if (event.attribute('TargetMode') != 'External')
      event.attribute('Id')!: (
        type: event.attribute('Type')!.split('/').last,
        path: p.posix
            .normalize(p.posix.join('/xl', event.attribute('Target')))
            .substring(1),
      ),
};

String? _only(Map<String, _Target> targets, String type) =>
    targets.values.where((target) => target.type == type).firstOrNull?.path;

Iterable<XmlStartElementEvent> _elements(String xml, String name) =>
    officeXmlEvents(xml)
        .whereType<XmlStartElementEvent>()
        .where((event) => event.localName == name);

/// Chữ của từng `<si>`, bỏ phiên âm (`<rPh>`).
List<String> _sharedStrings(String xml) {
  final strings = <String>[];
  final text = _TextReader();
  for (final event in officeXmlEvents(xml)) {
    if (event case XmlStartElementEvent(localName: 'si')) {
      text.clear();
      if (event.isSelfClosing) strings.add('');
    }
    text.read(event);
    if (event case XmlEndElementEvent(localName: 'si')) {
      strings.add(text.take());
    }
  }
  return strings;
}

/// Gom chữ trong các thẻ `<t>`.
class _TextReader {
  final _text = StringBuffer();
  bool _inText = false;
  bool _inPhonetic = false;

  void clear() => _text.clear();

  void read(XmlEvent event) {
    switch (event) {
      case XmlStartElementEvent(isSelfClosing: false, localName: 't'):
        _inText = !_inPhonetic;
      case XmlEndElementEvent(localName: 't'):
        _inText = false;
      case XmlStartElementEvent(isSelfClosing: false, localName: 'rPh'):
        _inPhonetic = true;
      case XmlEndElementEvent(localName: 'rPh'):
        _inPhonetic = false;
      case XmlTextEvent(:final value) || XmlCDATAEvent(:final value)
          when _inText:
        _text.write(value);
      default:
    }
  }

  /// Excel viết ký tự điều khiển thành `_x000D_`.
  String take() {
    final text = _text.toString().replaceAllMapped(
      _escaped,
      (match) => String.fromCharCode(int.parse(match[1]!, radix: 16)),
    );
    _text.clear();
    return text;
  }

  static final _escaped = RegExp('_x([0-9A-Fa-f]{4})_');
}

final _cellReference = RegExp(r'^([A-Z]+)(\d+)$');

ImportSheet? _readSheet(
  String name,
  String xml,
  List<String> strings,
  List<NumberFormat> formats,
) {
  final sheet = SheetBuilder();
  var row = 0;
  var column = 0;
  var cells = ['', ''];
  String? type;
  String? style;
  final inline = _TextReader();
  final value = StringBuffer();
  var inValue = false;
  for (final event in officeXmlEvents(xml)) {
    inline.read(event);
    switch (event) {
      // Số dòng và địa chỉ ô được phép vắng: khi đó là ngay sau cái trước.
      case XmlStartElementEvent(localName: 'row'):
        final number = event.attribute('r');
        row = number == null ? row + 1 : int.parse(number);
        column = 0;
        cells = ['', ''];
      case XmlStartElementEvent(localName: 'c'):
        column = _column(event.attribute('r')) ?? column + 1;
        type = event.attribute('t');
        style = event.attribute('s');
        value.clear();
        inline.clear();
      case XmlStartElementEvent(isSelfClosing: false, localName: 'v'):
        inValue = true;
      case XmlEndElementEvent(localName: 'v'):
        inValue = false;
      case XmlTextEvent(value: final text) when inValue:
        value.write(text);
      case XmlEndElementEvent(localName: 'c') when column <= cells.length:
        cells[column - 1] = switch (type) {
          'inlineStr' => inline.take(),
          's' => strings[int.parse('$value')],
          'b' => '$value' == '1' ? 'TRUE' : 'FALSE',
          // Ô lỗi như #DIV/0! không có lời thoại.
          'e' => '',
          'str' || 'd' => '$value',
          _ when value.isEmpty => '',
          _ => formatNumber(
            double.parse('$value'),
            formats.elementAtOrNull(int.parse(style ?? '0')) ??
                NumberFormat.general,
          ),
        };
      case XmlEndElementEvent(localName: 'row'):
        sheet.add(row, cells[0], cells[1]);
      default:
    }
  }
  return sheet.build(name);
}

/// Số thứ tự của cột trong địa chỉ như "B12", từ 1.
int? _column(String? reference) {
  final letters = _cellReference.firstMatch(reference ?? '')?[1];
  return letters?.codeUnits.fold<int>(0, (n, unit) => n * 26 + unit - 0x40);
}

extension on XmlStartElementEvent {
  String? attribute(String localName) =>
      getAttribute(localName, namespaceUri: '*');
}
