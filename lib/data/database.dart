import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/character.dart';
import '../domain/project.dart';
import '../domain/segment.dart';
import 'database.steps.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Projects,
    Characters,
    Segments,
    AudioCache,
    Exports,
    Pronunciations,
    FavoriteVoices,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: _upgrade,
    // SQLite tắt khoá ngoại theo mặc định; thiếu dòng này thì không cascade.
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
  );
}

final OnUpgrade _upgrade = stepByStep(
  // v2: chỉ mục cho các cột khoá ngoại, vì SQLite không tự tạo.
  from1To2: (m, schema) async {
    await m.createIndex(schema.charactersByProject);
    await m.createIndex(schema.segmentsByProject);
    await m.createIndex(schema.segmentsByCharacter);
    await m.createIndex(schema.exportsByProject);
  },
  // v3: giọng yêu thích.
  from2To3: (m, schema) async {
    await m.createTable(schema.favoriteVoices);
  },
);

/// Mở DB của app. SQLite chạy trong isolate nền do Drift tạo, nên đọc và ghi
/// không chặn main isolate.
QueryExecutor openDatabaseConnection({String name = 'listening_studio'}) =>
    driftDatabase(
      name: name,
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
