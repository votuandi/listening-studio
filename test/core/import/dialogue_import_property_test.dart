@Tags(['property'])
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/csv_import.dart';
import 'package:listening_studio/domain/dialogue_import.dart';

/// Ghi ô như Excel: chỉ đặt trong nháy kép khi cần.
String _cell(String text, String delimiter) =>
    text.contains(RegExp('[$delimiter"\r\n]'))
    ? '"${text.replaceAll('"', '""')}"'
    : text;

void main() {
  test('2.000 tệp .csv ngẫu nhiên: không mất, thêm hay gán nhầm lượt nào', () {
    const names = ['Tom', 'Ann', 'Bác Tư', 'Mr. Lee', "O'Neil", 'Eve'];
    const pieces = [
      'Hi', 'yes, please', 'wait; now', '"Stop"', 'xin chào', '5.50', //
      'line\nbreak', 'a\tb', 'OK!', '🙂',
    ];
    for (var seed = 0; seed < 2000; seed++) {
      final random = Random(seed);
      final cast = ([
        ...names,
      ]..shuffle(random)).sublist(0, 2 + random.nextInt(names.length - 1));
      // Như giáo viên gõ: khác hoa thường, thừa khoảng trắng, bỏ trống tên.
      String typed(String name) => switch (random.nextInt(4)) {
        0 => name.toUpperCase(),
        1 => ' ${name.toLowerCase()} ',
        _ => name,
      };
      final table = <(String, String)>[];
      final expected = <(String, String)>[];
      var speaker = '';
      var skipped = 0;
      final count = 4 + random.nextInt(20);
      for (var i = 0; i < count; i++) {
        final repeat = i > 0 && random.nextInt(5) == 0;
        if (!repeat) speaker = cast[random.nextInt(cast.length)];
        final empty = i > 0 && i < count - 1 && random.nextInt(8) == 0;
        final line = empty
            ? ''
            : [
                for (var n = 1 + random.nextInt(4); n > 0; n--)
                  pieces[random.nextInt(pieces.length)],
              ].join(' ');
        table.add((repeat ? '' : typed(speaker), line));
        if (empty) {
          skipped++;
        } else {
          // Tab thành dấu cách, như khi import .txt và .docx.
          expected.add((speaker.toLowerCase(), line.replaceAll('\t', ' ')));
        }
      }
      final delimiter = const [',', ';', '\t'][random.nextInt(3)];
      final newline = random.nextBool() ? '\r\n' : '\n';
      final hasHeader = random.nextBool();
      final csv = [
        if (hasHeader) 'Nhân vật${delimiter}Lời thoại',
        for (final (a, b) in table)
          '${_cell(a, delimiter)}$delimiter${_cell(b, delimiter)}',
      ].join(newline);

      final sheet = parseCsv(random.nextBool() ? '\uFEFF$csv' : csv)!;
      final reason = 'seed $seed\n$csv';
      expect(sheet.hasHeader, hasHeader, reason: reason);
      final plan = ImportPlan(sheet, hasHeader: sheet.hasHeader);
      expect(
        [for (final t in plan.turns) (t.speaker.toLowerCase(), t.line)],
        expected,
        reason: reason,
      );
      expect(plan.skippedCount, skipped, reason: reason);
      // Một người chỉ có một cách viết tên.
      final speakers = {for (final turn in plan.turns) turn.speaker};
      expect(speakers, hasLength(plan.speakerCount), reason: reason);
      expect(plan.canImport, speakers.length <= 4, reason: reason);
    }
  });
}
