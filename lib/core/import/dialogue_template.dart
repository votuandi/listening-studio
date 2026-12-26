import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

const dialogueTemplateName = 'mau-hoi-thoai.xlsx';
const xlsxMimeType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Chữ tiếng Việt trong file mẫu. [speaker] và [line] phải là tiêu đề mà
/// `header_labels.dart` nhận ra. [guide] có dòng đầu là tiêu đề.
typedef DialogueTemplateText = ({
  String sheet,
  String speaker,
  String line,
  String guideSheet,
  List<String> guide,
});

const _examples = [
  ('Receptionist', 'Good morning, Riverside Hotel. How can I help you?'),
  ('Guest', "Hi, I'd like to book a room for two nights, please."),
  ('Receptionist', 'Certainly. Would you like a single or a double room?'),
  ('Guest', 'A double room, please. Is breakfast included?'),
  ('Receptionist', 'Yes, breakfast is served from 7 to 10 a.m.'),
  ('Guest', "That's perfect. Thank you very much."),
];

const _header = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const _main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _package = 'http://schemas.openxmlformats.org/package/2006';
const _relationships =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _contentType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml';

/// Vị trí trong `<cellXfs>`.
const _titleStyle = 1;
const _textStyle = 2;

/// Font 1 là chữ đậm. Định dạng 49 là Text, để Excel giữ nguyên chữ giáo viên
/// gõ như "1/2" hay "7:30" thay vì đổi thành ngày giờ.
const _styles =
    '<fonts count="2"><font><sz val="11"/><name val="Arial"/></font>'
    '<font><b/><sz val="11"/><name val="Arial"/></font></fonts>'
    '<fills count="2"><fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill></fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/>'
    '</border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" '
    'borderId="0"/></cellStyleXfs>'
    '<cellXfs count="3">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="49" fontId="1" fillId="0" borderId="0" xfId="0" '
    'applyNumberFormat="1" applyFont="1"/>'
    '<xf numFmtId="49" fontId="0" fillId="0" borderId="0" xfId="0" '
    'applyNumberFormat="1" applyAlignment="1">'
    '<alignment vertical="top" wrapText="1"/></xf>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/>'
    '</cellStyles>';

/// File .xlsx mẫu: một sheet hội thoại có tiêu đề và 6 dòng ví dụ, một sheet
/// hướng dẫn. Không ghi `docProps` nên không có tên tác giả hay tên app.
Uint8List buildDialogueTemplate(DialogueTemplateText text) {
  final strings = <String>[];
  String cell(String reference, String value, int style) {
    strings.add('<si><t>${_escape(value)}</t></si>');
    return '<c r="$reference" s="$style" t="s"><v>${strings.length - 1}</v></c>';
  }

  final dialogue = [
    for (final (i, (speaker, line)) in [
      (text.speaker, text.line),
      ..._examples,
    ].indexed)
      '<row r="${i + 1}">'
          '${cell('A${i + 1}', speaker, i == 0 ? _titleStyle : _textStyle)}'
          '${cell('B${i + 1}', line, i == 0 ? _titleStyle : _textStyle)}</row>',
  ].join();
  // Đặt ở cột C, sau hai cột hẹp làm lề: import chỉ đọc cột A và B nên không
  // hiện sheet này cho giáo viên chọn nhầm.
  final guide = [
    for (final (i, line) in text.guide.indexed)
      '<row r="${i + 1}">'
          '${cell('C${i + 1}', line, i == 0 ? _titleStyle : _textStyle)}</row>',
  ].join();

  return _zip({
    '[Content_Types].xml':
        '<Types xmlns="$_package/content-types">'
        '<Default Extension="rels" ContentType="application/'
        'vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '${[
          for (final (path, type) in [('workbook', 'sheet.main'), ('worksheets/sheet1', 'worksheet'), ('worksheets/sheet2', 'worksheet'), ('styles', 'styles'), ('sharedStrings', 'sharedStrings')]) '<Override PartName="/xl/$path.xml" ContentType="$_contentType.$type+xml"/>',
        ].join()}'
        '</Types>',
    '_rels/.rels': _links([('officeDocument', 'xl/workbook.xml')]),
    'xl/workbook.xml':
        '<workbook xmlns="$_main" xmlns:r="$_relationships"><sheets>'
        '<sheet name="${_escape(text.sheet)}" sheetId="1" r:id="rId1"/>'
        '<sheet name="${_escape(text.guideSheet)}" sheetId="2" r:id="rId2"/>'
        '</sheets></workbook>',
    'xl/_rels/workbook.xml.rels': _links([
      ('worksheet', 'worksheets/sheet1.xml'),
      ('worksheet', 'worksheets/sheet2.xml'),
      ('styles', 'styles.xml'),
      ('sharedStrings', 'sharedStrings.xml'),
    ]),
    'xl/styles.xml': '<styleSheet xmlns="$_main">$_styles</styleSheet>',
    'xl/sharedStrings.xml':
        '<sst xmlns="$_main" count="${strings.length}" '
        'uniqueCount="${strings.length}">${strings.join()}</sst>',
    // Dòng tiêu đề đứng yên khi cuộn.
    'xl/worksheets/sheet1.xml':
        '<worksheet xmlns="$_main"><sheetViews><sheetView tabSelected="1" '
        'workbookViewId="0"><pane ySplit="1" topLeftCell="A2" '
        'activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>'
        '<cols>${_column(1, 20)}${_column(2, 70)}</cols>'
        '<sheetData>$dialogue</sheetData></worksheet>',
    'xl/worksheets/sheet2.xml':
        '<worksheet xmlns="$_main"><cols>'
        '<col min="1" max="2" width="2" customWidth="1"/>${_column(3, 90)}'
        '</cols><sheetData>$guide</sheetData></worksheet>',
  });
}

String _column(int number, int width) =>
    '<col min="$number" max="$number" width="$width" style="$_textStyle" '
    'customWidth="1"/>';

String _links(List<(String type, String target)> links) =>
    '<Relationships xmlns="$_package/relationships">'
    '${[for (final (i, (type, target)) in links.indexed) '<Relationship Id="rId${i + 1}" Type="$_relationships/$type" Target="$target"/>'].join()}'
    '</Relationships>';

String _escape(String text) => const HtmlEscape().convert(text);

Uint8List _zip(Map<String, String> parts) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in parts.entries) {
    archive.add(ArchiveFile.bytes(key, utf8.encode('$_header$value')));
  }
  return ZipEncoder().encodeBytes(archive);
}
