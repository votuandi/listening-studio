import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/dialogue_import.dart';
import 'package:listening_studio/domain/project_summary.dart';

ImportSheet _sheet(List<(String, String)> rows, {bool hasHeader = false}) =>
    ImportSheet(
      name: 'Sheet1',
      hasHeader: hasHeader,
      rows: [
        for (final (i, (speaker, line)) in rows.indexed)
          ImportRow(
            number: i + 1,
            speaker: speaker,
            line: line,
            wordCount: countWords(line),
          ),
      ],
    );

Character _character(int id, String name, int color) => Character(
  id: id,
  projectId: 1,
  name: name,
  voiceId: null,
  order: id,
  colorIndex: color,
);

void main() {
  List<(String, String)> turns(ImportPlan plan) => [
    for (final (:speaker, :line) in plan.turns) (speaker, line),
  ];
  Map<String, int> cast(ImportPlan plan) => {
    for (final c in plan.characters) c.name: c.turnCount,
  };

  test('gộp tên khác hoa thường, lấy cách viết đầu tiên', () {
    final plan = ImportPlan(
      _sheet([('Tom', 'a'), ('TOM', 'b'), ('Hoà', 'c'), ('hoà', 'd')]),
      hasHeader: false,
    );
    expect(turns(plan), [
      ('Tom', 'a'),
      ('Tom', 'b'),
      ('Hoà', 'c'),
      ('Hoà', 'd'),
    ]);
    expect(plan.speakerCount, 2);
    expect(plan.canImport, isTrue);
  });

  test('ô tên trống lấy nhân vật của dòng ngay trên, kể cả dòng bị bỏ qua', () {
    final plan = ImportPlan(
      _sheet([
        ('', 'chưa có ai'),
        ('Tom', 'a'),
        ('', 'b'),
        ('Ann', ''),
        ('', 'c'),
        ('', ''),
        ('', 'd'),
      ]),
      hasHeader: false,
    );
    expect(turns(plan), [
      ('Tom', 'a'),
      ('Tom', 'b'),
      ('Ann', 'c'),
      ('Ann', 'd'),
    ]);
    expect(
      [for (final row in plan.rows) (row.row.number, row.speaker, row.skipped)],
      [
        (1, '', SkipReason.noSpeaker),
        (2, 'Tom', null),
        (3, 'Tom', null),
        (4, 'Ann', SkipReason.emptyLine),
        (5, 'Ann', null),
        (6, '', SkipReason.emptyLine),
        (7, 'Ann', null),
      ],
    );
    expect((plan.turnCount, plan.skippedCount), (4, 3));
  });

  test('dòng tiêu đề không là lượt thoại; tắt đi thì có', () {
    final sheet = _sheet([('Speaker', 'Line'), ('Tom', 'a')]);
    expect(turns(ImportPlan(sheet, hasHeader: true)), [('Tom', 'a')]);
    expect(turns(ImportPlan(sheet, hasHeader: false)), hasLength(2));
  });

  test('tên chỉ có dòng trống lời thoại không tính là nhân vật', () {
    final plan = ImportPlan(
      _sheet([for (final n in 'ABCD'.split('')) (n, 'x'), ('E', '')]),
      hasHeader: false,
    );
    expect(plan.speakerCount, 4);
    expect(plan.canImport, isTrue);
  });

  test('năm tên thì chặn; gộp dây chuyền hoặc bỏ bớt thì được', () {
    final sheet = _sheet([
      ('Tom', '1'),
      ('Tommy', '2'),
      ('', '3'),
      ('Ann', '4'),
      ('Bob', '5'),
      ('Eve', '6'),
    ]);
    ImportPlan plan({
      Map<String, String> merged = const {},
      Set<String> removed = const {},
    }) => ImportPlan(sheet, hasHeader: false, merged: merged, removed: removed);
    expect(plan().hasTooManyCharacters, isTrue);
    expect(plan().canImport, isFalse);

    final merged = plan(merged: {'tommy': 'tom'});
    expect(cast(merged), {'Tom': 3, 'Ann': 1, 'Bob': 1, 'Eve': 1});
    expect(merged.canImport, isTrue);
    expect(cast(plan(merged: {'tommy': 'tom', 'tom': 'ann'})), {
      'Ann': 4,
      'Bob': 1,
      'Eve': 1,
    });

    // Bỏ một tên là bỏ cả dòng trống tên ngay dưới nó.
    final removed = plan(removed: {'tommy'});
    expect(turns(removed).map((t) => t.$2), ['1', '4', '5', '6']);
    expect(removed.skippedCount, 2);
    expect(removed.canImport, isTrue);
  });

  test('chèn vào cuối: nhân vật của bài được tính và giữ tên, màu', () {
    final project = [_character(1, 'Guest', 2), _character(2, 'Ann', 0)];
    final sheet = _sheet([('GUEST', 'a'), ('Tom', 'b'), ('Bob', 'c')]);
    final append = ImportPlan(
      sheet,
      hasHeader: false,
      cast: project,
      append: true,
    );
    expect(cast(append), {'Guest': 1, 'Ann': 0, 'Tom': 1, 'Bob': 1});
    expect(append.characters.map((c) => c.inProject), [
      true,
      true,
      false,
      false,
    ]);
    expect(append.rows.map((r) => r.colorIndex), [2, 1, 3]);
    expect(append.speakerCount, 3);
    expect(append.canImport, isTrue);
    final tooMany = ImportPlan(
      _sheet([('Tom', 'b'), ('Bob', 'c'), ('Eve', 'd')]),
      hasHeader: false,
      cast: project,
      append: true,
    );
    expect(tooMany.canImport, isFalse);

    final replace = ImportPlan(sheet, hasHeader: false, cast: project);
    expect(cast(replace), {'GUEST': 1, 'Tom': 1, 'Bob': 1});
    expect(replace.rows.map((r) => r.colorIndex), [2, 0, 1]);
  });

  test('không có lượt nào, tên quá dài, quá 5.000 từ thì chặn', () {
    ImportPlan plan(List<(String, String)> rows) =>
        ImportPlan(_sheet(rows), hasHeader: false);
    expect(plan([('Tom', '')]).canImport, isFalse);
    expect(plan([('a' * 30, 'x')]).canImport, isTrue);
    expect(plan([('a' * 31, 'x')]).hasTooLongName, isTrue);
    expect(plan([('a' * 31, 'x')]).canImport, isFalse);
    expect(plan([('Tom', 'x ' * 5000)]).canImport, isTrue);
    expect(plan([('Tom', 'x ' * 5001)]).isTooLong, isTrue);
    expect(plan([('Tom', 'x ' * 5001)]).canImport, isFalse);
  });

  test('hàng nghìn tên khác nhau vẫn tính nhanh', () {
    final sheet = _sheet([for (var i = 0; i < 10000; i++) ('Name $i', 'x')]);
    final watch = Stopwatch()..start();
    expect(ImportPlan(sheet, hasHeader: false).speakerCount, 10000);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
