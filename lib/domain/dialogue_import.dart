import 'character.dart';
import 'passage.dart';

/// Một dòng của bảng tính: cột A là tên nhân vật, cột B là lời thoại.
class ImportRow {
  const ImportRow({
    required this.number,
    required this.speaker,
    required this.line,
    required this.wordCount,
  });

  /// Số dòng như giáo viên thấy trong Excel, từ 1.
  final int number;

  /// Tên đã bỏ khoảng trắng thừa; rỗng khi ô trống.
  final String speaker;
  final String line;

  /// Số từ của [line].
  final int wordCount;
}

/// Một sheet, hoặc cả tệp .csv. Không có dòng trống ở đầu và cuối; dòng trống ở
/// giữa vẫn còn để cảnh báo.
class ImportSheet {
  const ImportSheet({
    required this.name,
    required this.rows,
    required this.hasHeader,
  });

  /// Rỗng với tệp .csv.
  final String name;

  /// Có ít nhất một dòng.
  final List<ImportRow> rows;

  /// Dòng đầu trông như tiêu đề; giáo viên đổi được.
  final bool hasHeader;
}

/// Một lượt thoại sẽ được đưa vào bài.
typedef ImportedTurn = ({String speaker, String line});

enum SkipReason {
  emptyLine,

  /// Ô tên trống mà phía trên chưa có nhân vật nào.
  noSpeaker,

  /// Giáo viên đã bỏ nhân vật này.
  removedSpeaker,
}

/// [speaker] là tên sau khi gộp, rỗng khi dòng không thuộc về ai. [skipped]
/// khác null thì dòng không được đưa vào bài.
typedef PlannedRow = ({
  ImportRow row,
  String speaker,
  int colorIndex,
  SkipReason? skipped,
});

/// Một nhân vật của bài sau khi import, kể cả khi đang có quá nhiều.
class PlannedCharacter {
  const PlannedCharacter({
    required this.key,
    required this.name,
    required this.turnCount,
    required this.inProject,
  });

  /// Xem [characterNameKey].
  final String key;
  final String name;

  /// Số lượt trong file.
  final int turnCount;

  /// Đang có trong bài và được giữ lại nên không bỏ được.
  final bool inProject;

  bool get isTooLong =>
      checkCharacterName(name, const []) == CharacterProblem.nameTooLong;
}

/// Những gì sẽ vào bài với các lựa chọn hiện tại của giáo viên.
class ImportPlan {
  ImportPlan._(this.rows, this.characters, this.wordCount);

  /// [cast] là nhân vật đang có của bài. Khi [append], họ được giữ lại và tính
  /// vào giới hạn. [merged] trỏ từ khoá của tên bị gộp tới khoá của tên giữ
  /// lại, [removed] là khoá của các tên bị bỏ.
  factory ImportPlan(
    ImportSheet sheet, {
    required bool hasHeader,
    List<Character> cast = const [],
    bool append = false,
    Map<String, String> merged = const {},
    Set<String> removed = const {},
  }) {
    String resolve(String key) {
      var current = key;
      while (merged.containsKey(current)) {
        current = merged[current]!;
      }
      return current;
    }

    final kept = {
      if (append)
        for (final character in cast) characterNameKey(character.name),
    };
    // Tên viết như trong bài, rồi tới cách viết đầu tiên trong file.
    final names = {
      if (append)
        for (final c in cast) characterNameKey(c.name): c.name,
    };
    final turnCounts = {for (final key in kept) key: 0};
    final found = <({ImportRow row, String key, SkipReason? skipped})>[];
    var wordCount = 0;
    var above = '';
    for (final row in sheet.rows.skip(hasHeader ? 1 : 0)) {
      if (row.speaker.isNotEmpty) {
        above = characterNameKey(row.speaker);
        names.putIfAbsent(above, () => row.speaker);
      }
      final key = resolve(above);
      final skipped = row.line.isEmpty
          ? SkipReason.emptyLine
          : key.isEmpty
          ? SkipReason.noSpeaker
          : removed.contains(key)
          ? SkipReason.removedSpeaker
          : null;
      if (skipped == null) {
        turnCounts.update(key, (count) => count + 1, ifAbsent: () => 1);
        wordCount += row.wordCount;
      }
      found.add((row: row, key: key, skipped: skipped));
    }
    final colors = _colors(turnCounts.keys, cast, append: append);
    return ImportPlan._(
      [
        for (final (:row, :key, :skipped) in found)
          (
            row: row,
            // Dòng trống hẳn thì không ghi tên lấy từ dòng trên.
            speaker: row.speaker.isEmpty && row.line.isEmpty
                ? ''
                : names[key] ?? '',
            colorIndex: colors[key] ?? 0,
            skipped: skipped,
          ),
      ],
      [
        for (final MapEntry(:key, value: turnCount) in turnCounts.entries)
          PlannedCharacter(
            key: key,
            name: names[key]!,
            turnCount: turnCount,
            inProject: kept.contains(key),
          ),
      ],
      wordCount,
    );
  }

  /// Mọi dòng trừ dòng tiêu đề.
  final List<PlannedRow> rows;

  /// Nhân vật giữ lại của bài, rồi tới các tên có lượt trong file.
  final List<PlannedCharacter> characters;
  final int wordCount;

  List<ImportedTurn> get turns => [
    for (final row in rows)
      if (row.skipped == null) (speaker: row.speaker, line: row.row.line),
  ];

  late final int turnCount = characters.fold(0, (sum, c) => sum + c.turnCount);
  int get skippedCount => rows.length - turnCount;

  /// Số nhân vật nói trong file.
  int get speakerCount => characters.where((c) => c.turnCount > 0).length;

  bool get hasTooManyCharacters => characters.length > maxCharacters;
  bool get hasTooLongName => characters.any((c) => c.isTooLong);
  bool get isTooLong => wordCount > maxPassageWords;
  bool get canImport =>
      turnCount > 0 && !hasTooManyCharacters && !hasTooLongName && !isTooLong;

  /// Màu mỗi nhân vật sẽ có, như `CharacterRepository` gán khi ghi: người đang
  /// có trong bài giữ màu cũ, người mới lấy màu đầu tiên còn trống.
  static Map<String, int> _colors(
    Iterable<String> keys,
    List<Character> cast, {
    required bool append,
  }) {
    final colors = {
      for (final character in cast)
        if (append || keys.contains(characterNameKey(character.name)))
          characterNameKey(character.name): character.colorIndex,
    };
    final used = colors.values.toSet();
    var next = 0;
    for (final key in keys) {
      if (colors.containsKey(key)) continue;
      while (used.contains(next)) {
        next++;
      }
      // Quá nhiều tên thì dùng lại màu, chỉ để hiện trong lúc chờ gộp.
      colors[key] = next++ % maxCharacters;
    }
    return colors;
  }
}
