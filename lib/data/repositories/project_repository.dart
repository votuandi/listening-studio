import 'package:drift/drift.dart';

import '../../domain/character.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../database.dart';
import 'character_repository.dart';

class ProjectRepository {
  ProjectRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  Future<Project> create({
    required String title,
    required ProjectType type,
    required ProjectAccent accent,
    String settingsJson = '{}',
  }) {
    final now = _clock();
    return _db
        .into(_db.projects)
        .insertReturning(
          ProjectsCompanion.insert(
            title: title,
            type: type,
            accent: accent,
            settingsJson: Value(settingsJson),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  /// Tạo bài với số thứ tự nhỏ nhất mà tiêu đề [titleFor] chưa bài nào dùng.
  /// Hội thoại có sẵn hai nhân vật A và B.
  Future<Project> createNumbered({
    required String Function(int number) titleFor,
    required ProjectType type,
    required ProjectAccent accent,
  }) => _db.transaction(() async {
    final title = _db.projects.title;
    final titles = await (_db.selectOnly(
      _db.projects,
    )..addColumns([title])).map((row) => row.read(title)!).get();
    final used = titles.toSet();
    var number = 1;
    while (used.contains(titleFor(number))) {
      number++;
    }
    final project = await create(
      title: titleFor(number),
      type: type,
      accent: accent,
    );
    if (type == ProjectType.dialogue) {
      final characters = CharacterRepository(_db, clock: _clock);
      for (var i = 0; i < minCharacters; i++) {
        await characters.create(projectId: project.id);
      }
    }
    return project;
  });

  Future<Project?> findById(int id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  /// Mới sửa nằm trước. Thời gian lưu tới giây nên bài cùng giây xếp theo id.
  /// [activeModelId] là model đang dùng để đọc: bài tạo bằng model khác thì cần
  /// tạo lại. Null khi máy không có gói nào, lúc đó bài đã tạo vẫn dùng được.
  Stream<List<ProjectSummary>> watchAll({String? activeModelId}) {
    final projects = _db.projects;
    final segments = _db.segments;
    final characters = _db.characters;
    final text = subqueryExpression<String>(
      _db.selectOnly(segments)
        ..addColumns([segments.content.groupConcat(separator: '\n')])
        ..where(segments.projectId.equalsExp(projects.id)),
    );
    final characterCount = subqueryExpression<int>(
      _db.selectOnly(characters)
        ..addColumns([countAll()])
        ..where(characters.projectId.equalsExp(projects.id)),
    );
    final audios = _db.projectAudios;
    final query =
        _db.select(projects).join([
            leftOuterJoin(audios, audios.projectId.equalsExp(projects.id)),
          ])
          ..addColumns([text, characterCount])
          ..orderBy([
            OrderingTerm.desc(projects.updatedAt),
            OrderingTerm.desc(projects.id),
          ]);
    return query
        .map(
          (row) => ProjectSummary(
            project: row.readTable(projects),
            characterCount: row.read(characterCount)!,
            wordCount: countWords(row.read(text) ?? ''),
            audioStatus: switch (row.readTableOrNull(audios)) {
              null => AudioStatus.notCreated,
              final audio => audioStatusOf(
                isStale: audio.isStale,
                modelId: audio.modelId,
                activeModelId: activeModelId,
              ),
            },
          ),
        )
        .watch();
  }

  /// Theo dõi một bài; null khi bài không còn.
  Stream<Project?> watchById(int id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).watchSingleOrNull();

  /// Chỉ đổi tiêu đề, để ô tiêu đề không ghi đè vùng giọng vừa đổi. Trả về
  /// false khi bài không còn.
  Future<bool> rename(int id, String title) async {
    final rows = await (_db.update(_db.projects)..where((p) => p.id.equals(id)))
        .write(
          ProjectsCompanion(title: Value(title), updatedAt: Value(_clock())),
        );
    return rows > 0;
  }

  /// Lưu tiêu đề, accent, tuỳ chỉnh và đặt lại thời gian sửa. Trả về false khi
  /// bài không còn.
  Future<bool> update(Project project) async {
    final rows =
        await (_db.update(
          _db.projects,
        )..where((p) => p.id.equals(project.id))).write(
          ProjectsCompanion(
            title: Value(project.title),
            accent: Value(project.accent),
            settingsJson: Value(project.settingsJson),
            updatedAt: Value(_clock()),
          ),
        );
    return rows > 0;
  }

  /// Xoá bài cùng nhân vật, lượt thoại và lịch sử xuất. Không xoá tệp âm thanh.
  Future<void> delete(int id) =>
      (_db.delete(_db.projects)..where((p) => p.id.equals(id))).go();
}

/// Bài nghe đã tạo không còn khớp với bài. Gọi trong cùng transaction với mọi
/// thay đổi làm khác điều sẽ nghe: chữ, thứ tự, người nói, giọng đọc.
Future<void> markAudioStale(AppDatabase db, int projectId) =>
    (db.update(db.projectAudios)..where((a) => a.projectId.equals(projectId)))
        .write(const ProjectAudiosCompanion(isStale: Value(true)));

/// Đặt lại thời gian sửa của bài khi nhân vật hoặc lượt thoại của nó đổi. Trả
/// về false khi bài không còn.
Future<bool> touchProject(AppDatabase db, int projectId, DateTime now) async {
  final rows =
      await (db.update(db.projects)..where((p) => p.id.equals(projectId)))
          .write(ProjectsCompanion(updatedAt: Value(now)));
  return rows > 0;
}
