import 'package:drift/drift.dart';

import '../database.dart';

/// Từ điển phát âm dùng chung cho mọi bài.
class PronunciationRepository {
  PronunciationRepository(this._db);

  final AppDatabase _db;

  /// Thêm từ mới, hoặc đổi cách đọc của từ đã có.
  Future<void> save({required String word, required String replacement}) => _db
      .into(_db.pronunciations)
      .insertOnConflictUpdate(
        PronunciationsCompanion.insert(word: word, replacement: replacement),
      );

  Stream<List<Pronunciation>> watchAll() => (_db.select(
    _db.pronunciations,
  )..orderBy([(p) => OrderingTerm.asc(p.word)])).watch();

  Future<void> delete(String word) =>
      (_db.delete(_db.pronunciations)..where((p) => p.word.equals(word))).go();
}
