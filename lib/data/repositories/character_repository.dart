import 'package:drift/drift.dart';

import '../../domain/character.dart';
import '../database.dart';
import 'project_repository.dart';

/// Mọi thay đổi ở đây cũng đặt lại thời gian sửa của bài.
class CharacterRepository {
  CharacterRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Thêm nhân vật vào cuối danh sách của bài.
  Future<Character> create({
    required int projectId,
    required String name,
    String? voiceId,
  }) => _db.transaction(() async {
    final last = _db.characters.order.max();
    final lastOrder =
        await (_db.selectOnly(_db.characters)
              ..addColumns([last])
              ..where(_db.characters.projectId.equals(projectId)))
            .map((row) => row.read(last))
            .getSingle();
    await touchProject(_db, projectId, _clock());
    return _db
        .into(_db.characters)
        .insertReturning(
          CharactersCompanion.insert(
            projectId: projectId,
            name: name,
            voiceId: Value(voiceId),
            order: (lastOrder ?? -1) + 1,
          ),
        );
  });

  Stream<List<Character>> watchByProject(int projectId) =>
      _byProject(projectId).watch();

  Future<List<Character>> getByProject(int projectId) =>
      _byProject(projectId).get();

  /// Trả về false khi nhân vật không còn.
  Future<bool> update(Character character) => _db.transaction(() async {
    final rows =
        await (_db.update(
          _db.characters,
        )..where((c) => c.id.equals(character.id))).write(
          CharactersCompanion(
            name: Value(character.name),
            voiceId: Value(character.voiceId),
            order: Value(character.order),
          ),
        );
    if (rows == 0) return false;
    await touchProject(_db, character.projectId, _clock());
    return true;
  });

  /// Báo lỗi khoá ngoại khi nhân vật còn lượt thoại.
  Future<void> delete(int id) => _db.transaction(() async {
    final deleted = await (_db.delete(
      _db.characters,
    )..where((c) => c.id.equals(id))).goAndReturn();
    for (final character in deleted) {
      await touchProject(_db, character.projectId, _clock());
    }
  });

  SimpleSelectStatement<$CharactersTable, Character> _byProject(
    int projectId,
  ) => _db.select(_db.characters)
    ..where((c) => c.projectId.equals(projectId))
    ..orderBy([
      (c) => OrderingTerm.asc(c.order),
      (c) => OrderingTerm.asc(c.id),
    ]);
}
