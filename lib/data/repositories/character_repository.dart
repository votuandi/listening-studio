import 'package:drift/drift.dart';

import '../../domain/character.dart';
import '../database.dart';

class CharacterRepository {
  CharacterRepository(this._db);

  final AppDatabase _db;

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
  Future<bool> update(Character character) async {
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
    return rows > 0;
  }

  /// Báo lỗi khoá ngoại khi nhân vật còn lượt thoại.
  Future<void> delete(int id) =>
      (_db.delete(_db.characters)..where((c) => c.id.equals(id))).go();

  SimpleSelectStatement<$CharactersTable, Character> _byProject(
    int projectId,
  ) => _db.select(_db.characters)
    ..where((c) => c.projectId.equals(projectId))
    ..orderBy([
      (c) => OrderingTerm.asc(c.order),
      (c) => OrderingTerm.asc(c.id),
    ]);
}
