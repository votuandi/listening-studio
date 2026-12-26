import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/dialogue_template.dart';
import 'package:listening_studio/core/import/xlsx_import.dart';
import 'package:listening_studio/domain/dialogue_import.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

const _text = (
  sheet: 'Hội thoại',
  speaker: 'Nhân vật',
  line: 'Lời thoại',
  guideSheet: 'Hướng dẫn & "mẹo"',
  guide: ['Cách điền', '1. Cột A < cột B'],
);

void main() {
  final bytes = buildDialogueTemplate(_text);
  final parts = {
    for (final file in ZipDecoder().decodeBytes(bytes))
      file.name: XmlDocument.parse(utf8.decode(file.readBytes()!)),
  };

  test('import lại: tự nhận tiêu đề, đủ 6 lượt, không dòng nào bị bỏ', () {
    // Sheet hướng dẫn không hiện ra để chọn nhầm.
    final sheet = parseXlsx(bytes).single;
    expect(sheet.name, 'Hội thoại');
    expect(sheet.hasHeader, isTrue);
    expect(sheet.rows, hasLength(7));
    final plan = ImportPlan(sheet, hasHeader: true);
    expect(plan.turnCount, 6);
    expect(plan.skippedCount, 0);
    expect(plan.canImport, isTrue);
    expect(
      [for (final c in plan.characters) c.name],
      ['Receptionist', 'Guest'],
    );
    expect(
      plan.turns.first.line,
      'Good morning, Riverside Hotel. How can I help you?',
    );
  });

  test('sheet hướng dẫn có đủ các dòng, ký tự đặc biệt giữ nguyên', () {
    final names = parts['xl/workbook.xml']!
        .findAllElements('sheet')
        .map((sheet) => sheet.getAttribute('name'));
    expect(names, ['Hội thoại', 'Hướng dẫn & "mẹo"']);
    final strings = [
      for (final si in parts['xl/sharedStrings.xml']!.findAllElements('si'))
        si.innerText,
    ];
    expect([
      for (final v in parts['xl/worksheets/sheet2.xml']!.findAllElements('v'))
        strings[int.parse(v.innerText)],
    ], _text.guide);
  });

  test('gói OOXML đủ phần: mọi liên kết có đích và có kiểu nội dung', () {
    final types = {
      for (final type in parts['[Content_Types].xml']!.findAllElements(
        'Override',
      ))
        type.getAttribute('PartName')!.substring(1),
    };
    final linked = <String>{};
    for (final (path, base) in [
      ('_rels/.rels', ''),
      ('xl/_rels/workbook.xml.rels', 'xl'),
    ]) {
      for (final link in parts[path]!.findAllElements('Relationship')) {
        linked.add(p.posix.join(base, link.getAttribute('Target')));
      }
    }
    expect(linked, types);
    expect(parts.keys, {
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/_rels/workbook.xml.rels',
      ...types,
    });
    // Excel đòi phần này đứng đầu.
    expect(parts.keys.first, '[Content_Types].xml');
  });

  test('không có siêu dữ liệu tác giả hay tên app', () {
    expect(parts.keys.where((name) => name.startsWith('docProps')), isEmpty);
  });
}
