import 'package:drift/drift.dart';

import '../database.dart';
import '../tables.dart';

/// Lịch sử xuất tệp của từng bài. Chỉ quản lý bản ghi, không đụng tệp.
class ExportRepository {
  ExportRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  Future<ExportRecord> create({
    required int projectId,
    required ExportFormat format,
    required String filePath,
    required int size,
  }) => _db
      .into(_db.exports)
      .insertReturning(
        ExportsCompanion.insert(
          projectId: projectId,
          format: format,
          filePath: filePath,
          size: size,
          createdAt: _clock(),
        ),
      );

  /// Mới xuất nằm trước.
  Stream<List<ExportRecord>> watchByProject(int projectId) =>
      (_db.select(_db.exports)
            ..where((e) => e.projectId.equals(projectId))
            ..orderBy([
              (e) => OrderingTerm.desc(e.createdAt),
              (e) => OrderingTerm.desc(e.id),
            ]))
          .watch();

  /// Lưu đường dẫn và dung lượng mới của tệp. Trả về false khi bản ghi không
  /// còn.
  Future<bool> update(ExportRecord record) async {
    final rows =
        await (_db.update(
          _db.exports,
        )..where((e) => e.id.equals(record.id))).write(
          ExportsCompanion(
            filePath: Value(record.filePath),
            size: Value(record.size),
          ),
        );
    return rows > 0;
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.exports)..where((e) => e.id.equals(id))).go();
}
