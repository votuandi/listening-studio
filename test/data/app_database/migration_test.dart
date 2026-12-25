import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

void main() {
  final verifier = SchemaVerifier(GeneratedHelper());

  test('bản schema mới nhất đã được chụp và khớp DB vừa tạo', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    expect(GeneratedHelper.versions.last, db.schemaVersion);
    // Đổi bảng mà quên tăng schemaVersion thì lỗi ở đây.
    await verifier.migrateAndValidate(db, db.schemaVersion);
  });

  for (final from in GeneratedHelper.versions) {
    for (final to in GeneratedHelper.versions.where((v) => v > from)) {
      test('nâng schema v$from lên v$to', () async {
        final db = AppDatabase(await verifier.startAt(from));
        addTearDown(db.close);
        await verifier.migrateAndValidate(db, to);
      });
    }
  }

  test('nâng v1 lên v2 giữ nguyên dữ liệu và bật khoá ngoại', () async {
    final schema = await verifier.schemaAt(1);

    final oldDb = v1.DatabaseAtV1(schema.newConnection());
    const statements = [
      "INSERT INTO projects VALUES (1, 'Hotel', 'dialogue', 'uk', "
          "'{\"speed\":0.9}', 1700000000, 1700000100)",
      "INSERT INTO characters VALUES (2, 1, 'Guest', 'bf_emma', 0)",
      "INSERT INTO segments VALUES (3, 1, 2, 'Hello.', 0, 0)",
      "INSERT INTO segments VALUES (4, 1, NULL, 'Bye.', 1, 1)",
      "INSERT INTO audio_cache VALUES ('h1', 'h1.wav', 900, 'kokoro', "
          '1700000000)',
      "INSERT INTO exports VALUES (5, 1, 'mp3', 'hotel.mp3', 2048, "
          '1700000000)',
      "INSERT INTO pronunciations VALUES ('Nguyen', 'Win')",
    ];
    for (final statement in statements) {
      await oldDb.customStatement(statement);
    }
    final before = await _dump(oldDb);
    expect(before.values.expand((rows) => rows), hasLength(statements.length));
    await oldDb.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 2);
    final foreignKeys = await db
        .customSelect('PRAGMA foreign_keys')
        .getSingle();
    expect(foreignKeys.data.values.single, 1);
    await db.close();

    final newDb = v2.DatabaseAtV2(schema.newConnection());
    addTearDown(newDb.close);
    expect(await _dump(newDb), before);
  });
}

Future<Map<String, List<Map<String, Object?>>>> _dump(
  GeneratedDatabase db,
) async => {
  for (final table in db.allTables)
    table.actualTableName: [
      for (final row
          in await db
              .customSelect('SELECT * FROM ${table.actualTableName} ORDER BY 1')
              .get())
        row.data,
    ],
};
