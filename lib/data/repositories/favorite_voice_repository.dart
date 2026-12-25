import 'package:drift/drift.dart';

import '../database.dart';

/// Giọng giáo viên đánh dấu ★, dùng chung cho mọi bài.
class FavoriteVoiceRepository {
  FavoriteVoiceRepository(this._db);

  final AppDatabase _db;

  Stream<Set<String>> watchAll() => _db
      .select(_db.favoriteVoices)
      .watch()
      .map((rows) => {for (final row in rows) row.voiceId});

  Future<void> add(String voiceId) => _db
      .into(_db.favoriteVoices)
      .insert(
        FavoriteVoicesCompanion.insert(voiceId: voiceId),
        mode: InsertMode.insertOrIgnore,
      );

  Future<void> remove(String voiceId) => (_db.delete(
    _db.favoriteVoices,
  )..where((v) => v.voiceId.equals(voiceId))).go();
}
