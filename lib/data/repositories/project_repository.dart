import 'package:drift/drift.dart';

import '../../domain/project.dart';
import '../database.dart';

class ProjectRepository {
  ProjectRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  Future<Project> create({
    required String title,
    required ProjectType type,
    required Accent accent,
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

  Future<Project?> findById(int id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  /// Mới sửa nằm trước. Thời gian lưu tới giây nên bài cùng giây xếp theo id.
  Stream<List<Project>> watchAll() =>
      (_db.select(_db.projects)..orderBy([
            (p) => OrderingTerm.desc(p.updatedAt),
            (p) => OrderingTerm.desc(p.id),
          ]))
          .watch();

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
