import 'package:drift/drift.dart';
import 'package:text_prep/text_prep.dart';

import '../../domain/character.dart';
import '../../domain/dialogue.dart';
import '../../domain/dialogue_import.dart';
import '../../domain/passage.dart';
import '../../domain/project.dart';
import '../../domain/segment.dart';
import '../database.dart';
import 'character_repository.dart';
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
    await _changed(projectId);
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
  Future<bool> update(Segment segment) => _updateFields(
    segment.id,
    SegmentsCompanion(
      characterId: Value(segment.characterId),
      content: Value(segment.content),
      order: Value(segment.order),
      paragraphIndex: Value(segment.paragraphIndex),
    ),
  );

  /// Chỉ đổi chữ, để lần tự lưu không ghi đè người nói hay thứ tự vừa đổi. Trả
  /// về false khi lượt thoại không còn.
  Future<bool> setContent(int id, String content) =>
      _updateFields(id, SegmentsCompanion(content: Value(content)));

  /// Trả về false khi lượt thoại không còn.
  Future<bool> setSpeaker(int id, int characterId) =>
      _updateFields(id, SegmentsCompanion(characterId: Value(characterId)));

  Future<bool> _updateFields(int id, SegmentsCompanion fields) =>
      _db.transaction(() async {
        final old = await _findById(id);
        if (old == null) return false;
        final changed = await (_db.update(
          _db.segments,
        )..where((s) => s.id.equals(id))).writeReturning(fields);
        final segment = changed.single;
        if (segment == old) {
          await touchProject(_db, old.projectId, _clock());
          return true;
        }
        await _changed(old.projectId);
        if (segment.content != old.content ||
            segment.characterId != old.characterId) {
          await _markStale([id]);
        }
        return true;
      });

  Future<Segment?> _findById(int id) => (_db.select(
    _db.segments,
  )..where((s) => s.id.equals(id))).getSingleOrNull();

  /// Bài sẽ nghe khác đi. Trả về false khi bài không còn.
  Future<bool> _changed(int projectId) async {
    await markAudioStale(_db, projectId);
    return touchProject(_db, projectId, _clock());
  }

  Future<void> _markStale(List<int> ids) =>
      (_db.update(_db.segments)..where((s) => s.id.isIn(ids))).write(
        const SegmentsCompanion(audioStale: Value(true)),
      );

  Future<void> delete(int id) => _db.transaction(() async {
    final deleted = await (_db.delete(
      _db.segments,
    )..where((s) => s.id.equals(id))).goAndReturn();
    for (final segment in deleted) {
      await _changed(segment.projectId);
    }
  });

  /// Chuyển một lượt tới vị trí [index] của bài, tính từ 0.
  Future<void> move(int id, int index) => _db.transaction(() async {
    final segment = await _findById(id);
    if (segment == null) return;
    final others = await getByProject(segment.projectId)
      ..removeWhere((s) => s.id == id);
    await _renumber(others..insert(index.clamp(0, others.length), segment));
    await _changed(segment.projectId);
  });

  /// Đưa lượt vừa xoá về vị trí [index]. Người nói đã bị xoá trong lúc đó thì
  /// lượt thuộc về nhân vật đầu tiên. Bài không còn thì không làm gì.
  Future<void> restore(Segment segment, int index) => _db.transaction(() async {
    final projectId = segment.projectId;
    if (!await _changed(projectId)) return;
    final cast = await CharacterRepository(_db).getByProject(projectId);
    final speaker = cast.any((c) => c.id == segment.characterId)
        ? segment.characterId
        : cast.firstOrNull?.id;
    final all = await getByProject(projectId);
    await _db
        .into(_db.segments)
        .insert(
          SegmentsCompanion.insert(
            id: Value(segment.id),
            projectId: projectId,
            characterId: Value(speaker),
            content: segment.content,
            order: segment.order,
            paragraphIndex: segment.paragraphIndex,
            audioStale: Value(segment.audioStale),
            renderedSpeed: Value(segment.renderedSpeed),
            dictionaryStale: Value(segment.dictionaryStale),
          ),
        );
    await _renumber(all..insert(index.clamp(0, all.length), segment));
  });

  /// Đánh lại thứ tự theo [segments], chỉ ghi những dòng đã đổi chỗ.
  Future<void> _renumber(List<Segment> segments) => _db.batch((batch) {
    for (final (i, segment) in segments.indexed) {
      if (segment.order == i) continue;
      batch.update(
        _db.segments,
        SegmentsCompanion(order: Value(i)),
        where: (s) => s.id.equals(segment.id),
      );
    }
  });

  /// Lượt đang gõ dở của bài.
  Future<TurnDraft> readDraft(int projectId) async {
    final row = await (_db.select(
      _db.turnDrafts,
    )..where((d) => d.projectId.equals(projectId))).getSingleOrNull();
    return row == null
        ? emptyTurnDraft
        : (speakerId: row.characterId, text: row.content);
  }

  /// Lưu lượt đang gõ dở; trống thì xoá. Trả về false khi bài không còn.
  Future<bool> saveDraft(int projectId, TurnDraft draft) =>
      _db.transaction(() async {
        if (!await touchProject(_db, projectId, _clock())) return false;
        if (draft.text.trim().isEmpty) {
          await _deleteDraft(projectId);
          return true;
        }
        // Người được chọn có thể vừa bị xoá.
        final cast = await CharacterRepository(_db).getByProject(projectId);
        final speakerId = cast.any((c) => c.id == draft.speakerId)
            ? draft.speakerId
            : null;
        await _db
            .into(_db.turnDrafts)
            .insertOnConflictUpdate(
              TurnDraftsCompanion.insert(
                projectId: Value(projectId),
                characterId: Value(speakerId),
                content: draft.text,
              ),
            );
        return true;
      });

  /// Thêm lượt vào cuối hội thoại và bỏ bản gõ dở trong cùng một lần ghi, nên
  /// app bị tắt lúc nào cũng không mất hay lặp lượt.
  Future<Segment> addTurn({
    required int projectId,
    required int speakerId,
    required String content,
  }) => _db.transaction(() async {
    final segment = await create(
      projectId: projectId,
      characterId: speakerId,
      content: content,
    );
    await _deleteDraft(projectId);
    return segment;
  });

  Future<void> _deleteDraft(int projectId) => (_db.delete(
    _db.turnDrafts,
  )..where((d) => d.projectId.equals(projectId))).go();

  /// Đưa hội thoại từ file vào bài: [append] thì nối vào cuối và giữ mọi nhân
  /// vật, nếu không thì thay hết lượt thoại và nhân vật. Lượt đang gõ dở được
  /// giữ. Hỏng giữa chừng thì bài không đổi.
  Future<void> importTurns(
    int projectId,
    List<ImportedTurn> turns, {
    required bool append,
  }) => _db.transaction(() async {
    if (!append) {
      await (_db.delete(
        _db.segments,
      )..where((s) => s.projectId.equals(projectId))).go();
    }
    final ids = await CharacterRepository(_db, clock: _clock).prepareCast(
      projectId,
      {for (final turn in turns) turn.speaker},
      keepOthers: append,
    );
    final start = ((await getByProject(projectId)).lastOrNull?.order ?? -1) + 1;
    await _db.batch((batch) {
      batch.insertAll(_db.segments, [
        for (final (i, turn) in turns.indexed)
          SegmentsCompanion.insert(
            projectId: projectId,
            characterId: Value(ids[characterNameKey(turn.speaker)]),
            content: turn.line,
            order: start + i,
            paragraphIndex: 0,
          ),
      ]);
    });
    await _changed(projectId);
  });

  /// Tạo hội thoại từ file; hỏng giữa chừng thì không để lại bài trống.
  Future<Project> createDialogue({
    required String title,
    required ProjectAccent accent,
    required List<ImportedTurn> turns,
  }) => _db.transaction(() async {
    final project = await ProjectRepository(
      _db,
      clock: _clock,
    ).create(title: title, type: ProjectType.dialogue, accent: accent);
    await importTurns(project.id, turns, append: false);
    return project;
  });

  /// Văn bản của một bài đoạn văn, đúng từng ký tự như lúc lưu.
  Future<String> readPassage(int projectId) async => joinParagraphs([
    for (final segment in await getByProject(projectId)) segment.content,
  ]);

  /// Tạo bài đoạn văn có sẵn nội dung; hỏng giữa chừng thì không để lại bài
  /// trống.
  Future<Project> createPassage({
    required String title,
    required ProjectAccent accent,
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
        final oldTexts = [for (final segment in old) segment.content];
        if (!_isSameText(oldTexts, paragraphs)) {
          await markAudioStale(_db, projectId);
        }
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
                  audioStale: content == old[i].content
                      ? const Value.absent()
                      : const Value(true),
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

  static bool _isSameText(List<String> a, List<String> b) =>
      a.length == b.length && a.indexed.every((text) => b[text.$1] == text.$2);

  SimpleSelectStatement<$SegmentsTable, Segment> _byProject(int projectId) =>
      _db.select(_db.segments)
        ..where((s) => s.projectId.equals(projectId))
        ..orderBy([
          (s) => OrderingTerm.asc(s.order),
          (s) => OrderingTerm.asc(s.id),
        ]);
}
