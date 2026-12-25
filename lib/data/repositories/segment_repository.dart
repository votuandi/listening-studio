import 'package:drift/drift.dart';

import '../../domain/segment.dart';
import '../database.dart';

class SegmentRepository {
  SegmentRepository(this._db);

  final AppDatabase _db;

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
  Future<bool> update(Segment segment) async {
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
    return rows > 0;
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.segments)..where((s) => s.id.equals(id))).go();

  SimpleSelectStatement<$SegmentsTable, Segment> _byProject(int projectId) =>
      _db.select(_db.segments)
        ..where((s) => s.projectId.equals(projectId))
        ..orderBy([
          (s) => OrderingTerm.asc(s.order),
          (s) => OrderingTerm.asc(s.id),
        ]);
}
