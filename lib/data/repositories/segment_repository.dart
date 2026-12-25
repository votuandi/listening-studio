import 'package:drift/drift.dart';
import 'package:text_prep/text_prep.dart';

import '../../domain/passage.dart';
import '../../domain/project.dart';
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

  /// Văn bản của một bài đoạn văn, đúng từng ký tự như lúc lưu.
  Future<String> readPassage(int projectId) async => joinParagraphs([
    for (final segment in await getByProject(projectId)) segment.content,
  ]);

  /// Tạo bài đoạn văn có sẵn nội dung; hỏng giữa chừng thì không để lại bài
  /// trống.
  Future<Project> createPassage({
    required String title,
    required Accent accent,
    required String text,
  }) => _db.transaction(() async {
    final project = await ProjectRepository(
      _db,
      clock: _clock,
    ).create(title: title, type: ProjectType.passage, accent: accent);
    await savePassage(project.id, text);
    return project;
  });

  /// Lưu văn bản, mỗi đoạn một dòng; đoạn không đổi thì không ghi lại. Trả về
  /// false khi bài không còn.
  Future<bool> savePassage(int projectId, String text) =>
      _db.transaction(() async {
        if (!await touchProject(_db, projectId, _clock())) return false;
        final paragraphs = splitParagraphs(text);
        final old = await getByProject(projectId);
        await _db.batch((batch) {
          for (final (i, content) in paragraphs.indexed) {
            if (i >= old.length) {
              batch.insert(
                _db.segments,
                SegmentsCompanion.insert(
                  projectId: projectId,
                  content: content,
                  order: i,
                  paragraphIndex: i,
                ),
              );
            } else if (old[i].copyWith(
                  content: content,
                  order: i,
                  paragraphIndex: i,
                ) !=
                old[i]) {
              batch.update(
                _db.segments,
                SegmentsCompanion(
                  content: Value(content),
                  order: Value(i),
                  paragraphIndex: Value(i),
                ),
                where: (s) => s.id.equals(old[i].id),
              );
            }
          }
          for (final segment in old.skip(paragraphs.length)) {
            batch.deleteWhere(_db.segments, (s) => s.id.equals(segment.id));
          }
        });
        return true;
      });

  SimpleSelectStatement<$SegmentsTable, Segment> _byProject(int projectId) =>
      _db.select(_db.segments)
        ..where((s) => s.projectId.equals(projectId))
        ..orderBy([
          (s) => OrderingTerm.asc(s.order),
          (s) => OrderingTerm.asc(s.id),
        ]);
}
