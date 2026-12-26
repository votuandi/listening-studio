import 'package:drift/drift.dart';

import '../database.dart';

/// Bảng tra audio đã sinh theo khoá câu. Chỉ quản lý bản ghi, không đụng tệp.
class AudioCacheRepository {
  AudioCacheRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Ghi bản mới; [hash] đã có thì thay bản cũ.
  Future<AudioCacheEntry> save({
    required String hash,
    required String filePath,
    required int durationMs,
    required String modelId,
    List<String> unknownWords = const [],
  }) async {
    final entry = AudioCacheCompanion.insert(
      hash: hash,
      filePath: filePath,
      durationMs: durationMs,
      modelId: modelId,
      createdAt: _clock(),
      unknownWords: Value(unknownWords),
    );
    return _db
        .into(_db.audioCache)
        .insertReturning(entry, onConflict: DoUpdate((_) => entry));
  }

  Future<AudioCacheEntry?> find(String hash) => (_db.select(
    _db.audioCache,
  )..where((a) => a.hash.equals(hash))).getSingleOrNull();

  /// Các khoá trong [hashes] đã có dòng → thời lượng tính bằng mili giây.
  Future<Map<String, int>> known(Iterable<String> hashes) async {
    final hash = _db.audioCache.hash;
    final durationMs = _db.audioCache.durationMs;
    final rows =
        await (_db.selectOnly(_db.audioCache)
              ..addColumns([hash, durationMs])
              ..where(hash.isIn(hashes)))
            .get();
    return {for (final row in rows) row.read(hash)!: row.read(durationMs)!};
  }

  Future<List<AudioCacheEntry>> getAll() => _db.select(_db.audioCache).get();

  Future<void> deleteAll() => _db.delete(_db.audioCache).go();

  Future<void> delete(Iterable<String> hashes) =>
      (_db.delete(_db.audioCache)..where((a) => a.hash.isIn(hashes))).go();
}
