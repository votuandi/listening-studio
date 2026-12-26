import 'dart:typed_data';

import 'package:xml/xml_events.dart';

import 'docx_numbering.dart';
import 'import_file.dart';
import 'office_file.dart';
import 'txt_import.dart';

/// Kích thước tối đa sau giải nén của `word/document.xml`, chặn zip bomb. Bài
/// 5.000 từ chiếm chưa tới 3 MB.
const maxDocxPartBytes = 16 * 1024 * 1024;

/// `styles.xml` và `numbering.xml` được dựng thành cây nên giới hạn thấp hơn.
const _maxTreePartBytes = 4 * 1024 * 1024;

/// Chữ trong một tệp .docx, đã chuẩn hoá như .txt. Mỗi đoạn cách nhau một dòng
/// trống, mỗi ô của bảng một dòng, số của danh sách thành chữ. Bỏ hình, header,
/// footer, footnote, bình luận và chữ đã xoá khi bật Track Changes.
///
/// Ném [ImportException] khi tệp đặt mật khẩu, là .doc hay .xls cũ, hoặc không
/// đọc được.
String parseDocx(Uint8List bytes) => parseOffice(bytes, () {
  final parts = readZipParts(
    bytes,
    (name) => const {
      'word/document.xml': maxDocxPartBytes,
      'word/numbering.xml': _maxTreePartBytes,
      'word/styles.xml': _maxTreePartBytes,
    }[name],
  );
  final document = parts['word/document.xml'];
  if (document == null) throw const ImportException(ImportFailure.unreadable);
  final reader = _DocumentReader(
    DocxNumbering.parse(
      numbering: parts['word/numbering.xml'],
      styles: parts['word/styles.xml'],
    ),
  );
  return normalizeImportedText(reader.read(document));
});

class _Paragraph {
  final text = StringBuffer();

  /// Đang ở trong `<w:pPr>`, nơi `<w:tab>` là vị trí tab chứ không phải chữ.
  bool inProperties = false;

  /// Dấu đoạn đã bị xoá: đoạn này nhập vào đoạn sau.
  bool isMarkDeleted = false;

  String? style;
  int? numId;
  int? level;
}

class _DocumentReader {
  _DocumentReader(this._numbering);

  /// Chữ đã xoá hoặc chuyển đi, thuộc tính cũ của đoạn, phiên âm trên chữ.
  static const _skipped = {'del', 'moveFrom', 'pPrChange', 'rt'};

  final DocxNumbering _numbering;
  final _output = StringBuffer();

  /// Đoạn trong text box nằm lồng trong đoạn chứa text box đó.
  final _paragraphs = <_Paragraph>[];

  /// Chữ của từng ô đang mở; bảng có thể lồng nhau.
  final _cells = <List<String>>[];
  int _openTables = 0;
  bool _followsCell = false;
  bool _inText = false;

  /// Chữ của các đoạn có dấu đoạn đã bị xoá, chờ nhập vào đoạn sau.
  final _merged = StringBuffer();

  String read(String xml) {
    String? prefix;
    var isRoot = true;
    var skipDepth = 0;
    for (final event in officeXmlEvents(xml)) {
      switch (event) {
        case XmlStartElementEvent():
          if (isRoot) {
            prefix = event.namespacePrefix;
            isRoot = false;
          }
          if (skipDepth > 0) {
            if (!event.isSelfClosing) skipDepth++;
            continue;
          }
          final isWord = event.namespacePrefix == prefix;
          if (isWord) _start(event);
          // `mc:Fallback` lặp lại nội dung text box cho Word cũ.
          if (isWord
              ? _skipped.contains(event.localName)
              : event.localName == 'Fallback') {
            if (!event.isSelfClosing) skipDepth = 1;
          } else if (isWord && event.isSelfClosing) {
            _end(event.localName);
          }
        case XmlEndElementEvent():
          if (skipDepth > 0) {
            skipDepth--;
          } else if (event.namespacePrefix == prefix) {
            _end(event.localName);
          }
        case XmlTextEvent(:final value) || XmlCDATAEvent(:final value)
            when _inText && skipDepth == 0:
          _paragraphs.lastOrNull?.text.write(value);
        default:
      }
    }
    if (_merged.isNotEmpty) _emit('$_merged');
    return _output.toString();
  }

  void _start(XmlStartElementEvent element) {
    final name = element.localName;
    if (name == 'p') {
      _paragraphs.add(_Paragraph());
    } else if (name == 'tbl') {
      // Chữ đứng trước bảng lồng trong cùng một ô.
      _endLine();
      if (_openTables++ == 0) _followsCell = false;
    } else if (name == 'tc') {
      _cells.add([]);
    }
    final paragraph = _paragraphs.lastOrNull;
    if (paragraph == null) return;
    if (name == 'pPr') paragraph.inProperties = true;
    if (paragraph.inProperties) {
      switch (name) {
        case 'pStyle':
          paragraph.style = element.wordValue;
        case 'numId':
          paragraph.numId = int.tryParse(element.wordValue ?? '');
        case 'ilvl':
          paragraph.level = int.tryParse(element.wordValue ?? '');
        case 'del' || 'moveFrom':
          paragraph.isMarkDeleted = true;
      }
      return;
    }
    switch (name) {
      case 't':
        _inText = true;
      case 'tab' || 'ptab':
        paragraph.text.write(' ');
      case 'br' || 'cr':
        paragraph.text.write('\n');
      case 'noBreakHyphen':
        paragraph.text.write('-');
    }
  }

  void _end(String name) {
    switch (name) {
      case 't':
        _inText = false;
      case 'pPr':
        _paragraphs.lastOrNull?.inProperties = false;
      case 'p':
        _endParagraph(_paragraphs.removeLast());
      case 'tc':
        _endLine();
        _cells.removeLast();
      case 'tbl':
        if (--_openTables == 0) _followsCell = false;
    }
  }

  void _endParagraph(_Paragraph paragraph) {
    if (paragraph.isMarkDeleted) {
      _merged.write(paragraph.text);
      return;
    }
    final text = '$_merged${paragraph.text}';
    _merged.clear();
    // Đoạn trống có số vẫn được Word đếm.
    final number = _numbering.next(
      style: paragraph.style,
      numId: paragraph.numId,
      level: paragraph.level,
    );
    if (text.trim().isEmpty) return;
    final line = number.isEmpty ? text : '$number $text';
    if (_cells.isEmpty) {
      _emit(line);
    } else {
      _cells.last.add(line);
    }
  }

  /// Ghi chữ đang có của ô trong cùng thành một dòng.
  void _endLine() {
    final cell = _cells.lastOrNull;
    if (cell == null || cell.isEmpty) return;
    _emit(cell.join(' ').replaceAll('\n', ' '));
    cell.clear();
  }

  void _emit(String text) {
    if (_output.isNotEmpty) _output.write(_followsCell ? '\n' : '\n\n');
    _output.write(text);
    _followsCell = _openTables > 0;
  }
}

extension on XmlStartElementEvent {
  /// Thuộc tính `w:val`.
  String? get wordValue => getAttribute('val', namespaceUri: '*');
}
