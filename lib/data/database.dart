import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:text_prep/text_prep.dart' show parseTags;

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
    TurnDrafts,
    ProjectAudios,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 12;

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
  // v4: màu cố định của nhân vật; hội thoại chưa có nhân vật nào thì có A và B
  // như bài mới tạo.
  from3To4: (m, schema) async {
    await m.alterTable(
      TableMigration(
        schema.characters,
        newColumns: [schema.characters.colorIndex],
        columnTransformer: {
          schema.characters.colorIndex: const CustomExpression<int>(
            '(SELECT COUNT(*) FROM characters AS c '
            'WHERE c.project_id = characters.project_id '
            'AND (c."order", c.id) < (characters."order", characters.id)) % 4',
          ),
        },
      ),
    );
    await m.database.customStatement(
      'INSERT INTO characters (project_id, name, "order", color_index) '
      'SELECT p.id, d.name, d.i, d.i FROM projects AS p, '
      "(SELECT 'A' AS name, 0 AS i UNION ALL SELECT 'B', 1) AS d "
      "WHERE p.type = 'dialogue' "
      'AND p.id NOT IN (SELECT project_id FROM characters) '
      'ORDER BY p.id, d.i',
    );
  },
  // v5: lượt thoại đang gõ dở.
  from4To5: (m, schema) async {
    await m.createTable(schema.turnDrafts);
  },
  // v6: giọng của đoạn văn và dấu "cần tạo lại" của từng lượt.
  from5To6: (m, schema) async {
    await m.addColumn(schema.projects, schema.projects.voiceId);
    await m.addColumn(schema.segments, schema.segments.audioStale);
  },
  // v7: từ lạ của câu đã lưu trong cache.
  from6To7: (m, schema) async {
    await m.addColumn(schema.audioCache, schema.audioCache.unknownWords);
  },
  // v8: bài nghe đã tạo.
  from7To8: (m, schema) async {
    await m.createTable(schema.projectAudios);
  },
  // v9: chỗ đang nghe dở của từng bài.
  from8To9: (m, schema) async {
    await m.addColumn(schema.projectAudios, schema.projectAudios.positionMs);
  },
  // v10: nhịp đọc theo bài và tốc độ riêng của nhân vật. Bài nghe đã có đều tạo
  // ở tốc độ 1.0x với khoảng nghỉ mặc định, nên vẫn là mới.
  from9To10: (m, schema) async {
    await m.addColumn(schema.characters, schema.characters.speedOffset);
    await m.addColumn(schema.segments, schema.segments.renderedSpeed);
    await m.addColumn(schema.projectAudios, schema.projectAudios.settingsJson);
    await m.createTable(schema.appSettings);
    await m.database.customStatement(
      'UPDATE segments SET rendered_speed = 100 '
      'WHERE project_id IN (SELECT project_id FROM project_audios)',
    );
  },
  // v11: tag inline (US-27), không đổi bảng. Bài nghe tạo trước đó đọc cả cú
  // pháp tag, nên các lượt có tag phải được đọc lại.
  from10To11: (m, schema) async {
    final rows = await m.database
        .customSelect(
          'SELECT id, project_id, "text" FROM segments '
          'WHERE project_id IN (SELECT project_id FROM project_audios) '
          "AND (\"text\" LIKE '%[%' OR \"text\" LIKE '%{%')",
        )
        .get();
    for (final row in rows) {
      if (parseTags(row.read<String>('text')).isEmpty) continue;
      await m.database.customStatement(
        'UPDATE segments SET audio_stale = 1 WHERE id = ?',
        [row.read<int>('id')],
      );
      await m.database.customStatement(
        'UPDATE project_audios SET is_stale = 1 WHERE project_id = ?',
        [row.read<int>('project_id')],
      );
    }
  },
  // v12: từ điển phát âm (US-29). Trước đó không màn nào ghi vào từ điển và
  // không bài nào dùng tới, nên mọi bài coi như tạo với từ điển trống.
  from11To12: (m, schema) async {
    await m.addColumn(schema.pronunciations, schema.pronunciations.matchCase);
    await m.addColumn(schema.segments, schema.segments.dictionaryStale);
    await m.addColumn(
      schema.projectAudios,
      schema.projectAudios.dictionaryJson,
    );
    await m.addColumn(
      schema.projectAudios,
      schema.projectAudios.staleAnnouncements,
    );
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
