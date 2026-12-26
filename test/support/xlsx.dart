import 'dart:typed_data';

import 'docx.dart';

const _main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _relationships =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

/// Tệp .xlsx tối thiểu. [sheets] là phần trong `<sheetData>` của từng sheet,
/// [strings] là phần trong `<sst>`, [styles] là phần trong `<styleSheet>`.
Uint8List xlsx(
  Map<String, String> sheets, {
  String? strings,
  String? styles,
  Set<String> hidden = const {},
  String target = 'worksheets/',
  Map<String, String> extra = const {},
  String? password,
}) {
  String relationship(String id, String type, String target) =>
      '<Relationship Id="$id" Type="$_relationships/$type" Target="$target"/>';
  final names = sheets.keys.toList();
  return zip({
    'xl/workbook.xml':
        '<workbook xmlns="$_main" xmlns:r="$_relationships"><sheets>'
        '${[for (final (i, name) in names.indexed) '<sheet name="$name" sheetId="${i + 7}" '
              '${hidden.contains(name) ? 'state="hidden" ' : ''}r:id="rId$i"/>'].join()}'
        '</sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
        'relationships">'
        '${[for (final i in names.indexed.map((e) => e.$1)) relationship('rId$i', 'worksheet', '${target}sheet$i.xml')].join()}'
        '${strings == null ? '' : relationship('strings', 'sharedStrings', 'sharedStrings.xml')}'
        '${styles == null ? '' : relationship('styles', 'styles', 'styles.xml')}'
        '</Relationships>',
    for (final (i, data) in sheets.values.indexed)
      'xl/worksheets/sheet$i.xml':
          '<worksheet xmlns="$_main"><sheetData>$data</sheetData></worksheet>',
    if (strings != null)
      'xl/sharedStrings.xml': '<sst xmlns="$_main">$strings</sst>',
    if (styles != null)
      'xl/styles.xml': '<styleSheet xmlns="$_main">$styles</styleSheet>',
    ...extra,
  }, password: password);
}

/// Một dòng với chữ ghi thẳng trong ô.
String xlsxRow(int number, String a, String b) =>
    '<row r="$number">'
    '<c r="A$number" t="inlineStr"><is><t>$a</t></is></c>'
    '<c r="B$number" t="inlineStr"><is><t>$b</t></is></c></row>';

/// Sheet có mỗi cặp là một dòng, từ dòng 1.
String xlsxRows(List<(String, String)> rows) =>
    [for (final (i, (a, b)) in rows.indexed) xlsxRow(i + 1, a, b)].join();
