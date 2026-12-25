import 'package:drift/drift.dart';

import '../../domain/segment.dart';
import '../database.dart';
import 'project_repository.dart';

/// Mọi thay đổi ở đây cũng đặt lại thời gian sửa của bài.
class SegmentRepository {
  SegmentRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Thêm một lượt vào cuối bài. [characterId] là null với đoạn văn.
  Future<Segment> create({
    required int projectId,
    required String content,
    int? characterId,
    int paragraphIndex = 0,
  }) => _db.transaction(() async {
    final last = _db.segments.order.max();
    final lastOrder =
        await (_db.selectOnly(_db.segments)
              ..addColumns([last])
              ..where(_db.segments.projectId.equals(projectId)))
            .map((row) => row.read(last))
            .getSingle();
    await touchProject(_db, projectId, _clock());
    return _db
        .into(_db.segments)
        .insertReturning(
          SegmentsCompanion.insert(
            projectId: projectId,
            characterId: Value(characterId),
            content: content,
            order: (lastOrder ?? -1) + 1,
            paragraphIndex: paragraphIndex,
          ),
        );
  });

  Stream<List<Segment>> watchByProject(int projectId) =>
      _byProject(projectId).watch();

  Future<List<Segment>> getByProject(int projectId) =>
      _byProject(projectId).get();

  /// Trả về false khi lượt thoại không còn.
  Future<bool> update(Segment segment) => _db.transaction(() async {
    final rows =
        await (_db.update(
          _db.segments,
        )..where((s) => s.id.equals(segment.id))).write(
          SegmentsCompanion(
            characterId: Value(segment.characterId),
            content: Value(segment.content),
            order: Value(segment.order),
            paragraphIndex: Value(segment.paragraphIndex),
          ),
        );
    if (rows == 0) return false;
    await touchProject(_db, segment.projectId, _clock());
    return true;
  });

  Future<void> delete(int id) => _db.transaction(() async {
    final deleted = await (_db.delete(
      _db.segments,
    )..where((s) => s.id.equals(id))).goAndReturn();
    for (final segment in deleted) {
      await touchProject(_db, segment.projectId, _clock());
    }
  });

  SimpleSelectStatement<$SegmentsTable, Segment> _byProject(int projectId) =>
      _db.select(_db.segments)
        ..where((s) => s.projectId.equals(projectId))
        ..orderBy([
          (s) => OrderingTerm.asc(s.order),
          (s) => OrderingTerm.asc(s.id),
        ]);
}
