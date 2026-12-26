import '../domain/project.dart';
import 'database.dart';
import 'repositories/character_repository.dart';
import 'repositories/project_repository.dart';
import 'repositories/segment_repository.dart';

const _passageTitle = 'A morning at the market';
const _passage = [
  'Anna goes to the market every Saturday morning. '
      'She buys fresh fruit, bread and a dozen eggs.',
  'After that, she meets her friend Tom at 9:30 for a cup of coffee.',
];

const _dialogueTitle = 'Hotel booking';
const _receptionist = 'Receptionist';
const _guest = 'Guest';
const _dialogue = [
  (_receptionist, 'Good morning. How can I help you?'),
  (_guest, "Hello. I'd like to book a double room for two nights."),
  (_receptionist, 'Certainly. May I have your name, please?'),
  (_guest, "It's Miller. M-I-double L-E-R."),
];

/// Dữ liệu cho trang `/dev/db`, chỉ dùng ở flavor dev.
class DevDatabase {
  DevDatabase(this._db);

  final AppDatabase _db;

  /// Số bản ghi theo tên bảng, phát lại mỗi khi một bảng đổi.
  Stream<Map<String, int>> watchRowCounts() {
    final tables = _db.allTables.toList();
    final counts = tables
        .map((t) => '(SELECT COUNT(*) FROM "${t.actualTableName}")')
        .join(', ');
    return _db
        .customSelect('SELECT $counts', readsFrom: tables.toSet())
        .watchSingle()
        .map((row) {
          final values = row.data.values.cast<int>().toList();
          return {
            for (final (i, table) in tables.indexed)
              table.actualTableName: values[i],
          };
        });
  }

  /// Thêm một đoạn văn và một hội thoại; lỗi giữa chừng thì không ghi gì.
  Future<void> seedSampleData() => _db.transaction(() async {
    final projects = ProjectRepository(_db);
    final characters = CharacterRepository(_db);
    final segments = SegmentRepository(_db);

    final passage = await projects.create(
      title: _passageTitle,
      type: ProjectType.passage,
      accent: ProjectAccent.us,
    );
    for (final (index, paragraph) in _passage.indexed) {
      await segments.create(
        projectId: passage.id,
        content: paragraph,
        paragraphIndex: index,
      );
    }

    final dialogue = await projects.create(
      title: _dialogueTitle,
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    final ids = {
      for (final name in [_receptionist, _guest])
        name: (await characters.create(projectId: dialogue.id, name: name)).id,
    };
    for (final (index, (speaker, line)) in _dialogue.indexed) {
      await segments.create(
        projectId: dialogue.id,
        characterId: ids[speaker],
        content: line,
        paragraphIndex: index,
      );
    }
  });
}
