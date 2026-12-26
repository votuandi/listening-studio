import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/favorite_voice_repository.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/pronunciation_repository.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v12.dart' as v12;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;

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

  test('nâng v2 lên v3 giữ nguyên dữ liệu, lưu được giọng yêu thích', () async {
    final schema = await verifier.schemaAt(2);
    final oldDb = v2.DatabaseAtV2(schema.newConnection());
    await oldDb.customStatement(
      "INSERT INTO projects VALUES (1, 'Hotel', 'dialogue', 'uk', '{}', "
      '1700000000, 1700000100)',
    );
    await oldDb.customStatement(
      "INSERT INTO pronunciations VALUES ('Nguyen', 'Win')",
    );
    final before = await _dump(oldDb);
    await oldDb.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 3);
    await FavoriteVoiceRepository(db).add('bm_george');
    await db.close();

    final newDb = v3.DatabaseAtV3(schema.newConnection());
    addTearDown(newDb.close);
    expect(await _dump(newDb), {
      ...before,
      'favorite_voices': [
        {'voice_id': 'bm_george'},
      ],
    });
  });

  test('nâng v3 lên v4 giữ nguyên dữ liệu, chia màu theo thứ tự nhân vật, '
      'thêm A và B cho hội thoại trống', () async {
    final schema = await verifier.schemaAt(3);
    final oldDb = v3.DatabaseAtV3(schema.newConnection());
    for (final statement in const [
      "INSERT INTO projects VALUES (1, 'Hotel', 'dialogue', 'uk', '{}', 1, 1)",
      "INSERT INTO projects VALUES (2, 'Farm', 'passage', 'uk', '{}', 1, 1)",
      "INSERT INTO projects VALUES (3, 'Empty', 'dialogue', 'uk', '{}', 1, 1)",
      // Thứ tự không trùng với id.
      "INSERT INTO characters VALUES (4, 1, 'Guest', 'bf_emma', 7)",
      "INSERT INTO characters VALUES (5, 1, 'Clerk', NULL, 2)",
      "INSERT INTO characters VALUES (6, 1, 'Manager', NULL, 7)",
      "INSERT INTO segments VALUES (7, 1, 4, 'Hello.', 0, 0)",
      "INSERT INTO segments VALUES (8, 2, NULL, 'One.', 0, 0)",
    ]) {
      await oldDb.customStatement(statement);
    }
    final before = await _dump(oldDb);
    await oldDb.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    await db.close();

    final newDb = v4.DatabaseAtV4(schema.newConnection());
    addTearDown(newDb.close);
    final after = await _dump(newDb);
    const colors = {4: 1, 5: 0, 6: 2};
    expect(after, {
      ...before,
      'characters': [
        for (final row in before['characters']!)
          {...row, 'color_index': colors[row['id']]},
        for (final (i, name) in ['A', 'B'].indexed)
          {
            'id': 7 + i,
            'project_id': 3,
            'name': name,
            'voice_id': null,
            'order': i,
            'color_index': i,
          },
      ],
    });
    final broken = await newDb.customSelect('PRAGMA foreign_key_check').get();
    expect(broken, isEmpty);
  });

  test('nâng v4 lên v5 giữ nguyên dữ liệu, lưu được lượt gõ dở', () async {
    final schema = await verifier.schemaAt(4);
    final oldDb = v4.DatabaseAtV4(schema.newConnection());
    for (final statement in const [
      "INSERT INTO projects VALUES (1, 'Hotel', 'dialogue', 'uk', '{}', 1, 1)",
      "INSERT INTO characters VALUES (2, 1, 'Guest', NULL, 0, 0)",
      "INSERT INTO segments VALUES (3, 1, 2, 'Hello.', 0, 0)",
    ]) {
      await oldDb.customStatement(statement);
    }
    final before = await _dump(oldDb);
    await oldDb.close();

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 5);
    // Kho dữ liệu của app đọc theo bản mới nhất nên không dùng được ở đây.
    await db
        .into(db.turnDrafts)
        .insert(
          TurnDraftsCompanion.insert(
            projectId: const Value(1),
            characterId: const Value(2),
            content: 'Bye',
          ),
        );
    await db.close();

    final newDb = v5.DatabaseAtV5(schema.newConnection());
    addTearDown(newDb.close);
    expect(await _dump(newDb), {
      ...before,
      'turn_drafts': [
        {'project_id': 1, 'character_id': 2, 'text': 'Bye'},
      ],
    });
  });

  // Mỗi phiên bản cũ đi thẳng lên bản mới nhất, như khi giáo viên cập nhật app.
  for (final version in [1, 2, 3, 4, 5]) {
    test('nâng v$version lên v6 giữ nguyên dữ liệu, chưa bài nào có giọng đoạn '
        'văn hay dấu cần tạo lại', () async {
      final schema = await verifier.schemaAt(version);
      final color = version < 4 ? '' : ', 0';
      for (final statement in [
        "INSERT INTO projects VALUES (1, 'Hotel', 'dialogue', 'uk', '{}', 1, 1)",
        "INSERT INTO projects VALUES (2, 'Farm', 'passage', 'us', '{}', 1, 1)",
        "INSERT INTO characters VALUES (3, 1, 'Guest', 'bf_emma', 0$color)",
        "INSERT INTO segments VALUES (4, 1, 3, 'Hello.', 0, 0)",
        "INSERT INTO segments VALUES (5, 2, NULL, 'One.', 0, 0)",
        if (version >= 5) "INSERT INTO turn_drafts VALUES (1, 3, 'Bye')",
      ]) {
        schema.rawDatabase.execute(statement);
      }

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      await db.close();

      final newDb = v6.DatabaseAtV6(schema.newConnection());
      addTearDown(newDb.close);
      final after = await _dump(newDb);
      Map<String, Object?> project(
        int id,
        String title,
        String type,
        String a,
      ) => {
        'id': id,
        'title': title,
        'type': type,
        'accent': a,
        'settings_json': '{}',
        'created_at': 1,
        'updated_at': 1,
        'voice_id': null,
      };
      expect(after['projects'], [
        project(1, 'Hotel', 'dialogue', 'uk'),
        project(2, 'Farm', 'passage', 'us'),
      ]);
      expect(after['characters'], [
        {
          'id': 3,
          'project_id': 1,
          'name': 'Guest',
          'voice_id': 'bf_emma',
          'order': 0,
          'color_index': 0,
        },
      ]);
      expect(after['segments'], [
        for (final (id, projectId, characterId, text) in [
          (4, 1, 3, 'Hello.'),
          (5, 2, null, 'One.'),
        ])
          {
            'id': id,
            'project_id': projectId,
            'character_id': characterId,
            'text': text,
            'order': 0,
            'paragraph_index': 0,
            'audio_stale': 0,
          },
      ]);
      expect(after['turn_drafts'], hasLength(version >= 5 ? 1 : 0));
      final broken = await newDb.customSelect('PRAGMA foreign_key_check').get();
      expect(broken, isEmpty);
    });
  }

  for (final version in [1, 2, 3, 4, 5, 6]) {
    test('nâng v$version lên v7 giữ nguyên dữ liệu và câu trong cache, chưa câu '
        'nào có từ lạ', () async {
      final schema = await verifier.schemaAt(version);
      final color = version < 4 ? '' : ', 0';
      final voiceColumn = version < 6 ? '' : ', voice_id';
      final voice = version < 6 ? '' : ", 'bf_emma'";
      final stale = version < 6 ? '' : ', 1';
      for (final statement in [
        'INSERT INTO projects (id, title, type, accent, created_at, '
            "updated_at$voiceColumn) VALUES (1, 'Hotel', 'dialogue', 'uk', 1, "
            '1$voice)',
        "INSERT INTO characters VALUES (3, 1, 'Guest', 'bf_emma', 0$color)",
        "INSERT INTO segments VALUES (4, 1, 3, 'Hello.', 0, 0$stale)",
        "INSERT INTO audio_cache VALUES ('h1', 'h1.wav', 900, 'kokoro', 1)",
        "INSERT INTO exports VALUES (5, 1, 'mp3', 'hotel.mp3', 2048, 1)",
        "INSERT INTO pronunciations VALUES ('Nguyen', 'Win')",
        if (version >= 3) "INSERT INTO favorite_voices VALUES ('bf_emma')",
        if (version >= 5) "INSERT INTO turn_drafts VALUES (1, 3, 'Bye')",
      ]) {
        schema.rawDatabase.execute(statement);
      }

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 7);
      final cached = await db.select(db.audioCache).getSingle();
      expect(cached.unknownWords, isEmpty);
      await db.close();

      final newDb = v7.DatabaseAtV7(schema.newConnection());
      addTearDown(newDb.close);
      final after = await _dump(newDb);
      expect(after['audio_cache'], [
        {
          'hash': 'h1',
          'file_path': 'h1.wav',
          'duration_ms': 900,
          'model_id': 'kokoro',
          'created_at': 1,
          'unknown_words': '[]',
        },
      ]);
      final project = after['projects']!.single;
      expect(project['title'], 'Hotel');
      expect(project['voice_id'], version < 6 ? null : 'bf_emma');
      final segment = after['segments']!.single;
      expect(segment['text'], 'Hello.');
      expect(segment['audio_stale'], version < 6 ? 0 : 1);
      for (final (table, since) in [
        ('characters', 1),
        ('exports', 1),
        ('pronunciations', 1),
        ('favorite_voices', 3),
        ('turn_drafts', 5),
      ]) {
        expect(
          after[table],
          hasLength(version >= since ? 1 : 0),
          reason: table,
        );
      }
      final broken = await newDb.customSelect('PRAGMA foreign_key_check').get();
      expect(broken, isEmpty);
    });
  }

  for (final version in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]) {
    test('nâng v$version lên v12 giữ nguyên dữ liệu; bài nghe đã có thì nghe từ '
        'đầu, lưu được bài vừa tạo', () async {
      final schema = await verifier.schemaAt(version);
      final color = version < 4 ? '' : ', 0';
      final speed = version < 10 ? '' : ', 0';
      final stale = switch (version) {
        < 6 => '',
        < 10 => ', 1',
        _ => ', 1, 100',
      };
      final words = version < 7 ? '' : ", '[\"Nguyen\"]'";
      for (final statement in [
        'INSERT INTO projects (id, title, type, accent, created_at, '
            "updated_at) VALUES (1, 'Hotel', 'dialogue', 'uk', 1, 1)",
        "INSERT INTO characters VALUES (3, 1, 'Guest', 'bf_emma', 0$color$speed)",
        "INSERT INTO segments VALUES (4, 1, 3, 'Hello.', 0, 0$stale)",
        "INSERT INTO audio_cache VALUES ('h1', 'h1.wav', 900, 'm', 1$words)",
        "INSERT INTO exports VALUES (5, 1, 'mp3', 'hotel.mp3', 2048, 1)",
        "INSERT INTO pronunciations VALUES ('Nguyen', 'Win')",
        if (version >= 3) "INSERT INTO favorite_voices VALUES ('bf_emma')",
        if (version >= 5) "INSERT INTO turn_drafts VALUES (1, 3, 'Bye')",
        if (version >= 8)
          'INSERT INTO project_audios (project_id, directory, duration_ms, '
              "model_id, is_stale, created_at) VALUES (1, 'old', 3000, 'm', 1, 1)",
      ]) {
        schema.rawDatabase.execute(statement);
      }
      final before = {
        for (final table in [
          'projects', 'characters', 'segments', 'audio_cache', //
          'exports', 'pronunciations',
          if (version >= 3) 'favorite_voices',
          if (version >= 5) 'turn_drafts',
        ])
          table: {...schema.rawDatabase.select('SELECT * FROM $table').single},
      };

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 12);
      final audios = ProjectAudioRepository(db);
      final kept = await audios.find(1);
      expect((
        kept?.directory,
        kept?.durationMs,
        kept?.isStale,
        kept?.positionMs,
      ), version < 8 ? (null, null, null, null) : ('old', 3000, true, 0));
      expect(kept?.dictionaryJson, version < 8 ? null : '[]');
      expect(await PronunciationRepository(db).getAll(), [
        (word: 'Nguyen', reading: 'Win', matchCase: false),
      ]);
      final script = (await audios.readScript(1, VoicePack.standard))!;
      await audios.save(script, directory: 'a', duration: Duration.zero);
      await db.close();

      final newDb = v12.DatabaseAtV12(schema.newConnection());
      addTearDown(newDb.close);
      final after = await _dump(newDb);
      expect(after['project_audios'], hasLength(1));
      for (final MapEntry(key: table, value: row) in before.entries) {
        expect(
          after[table]!.single,
          // Tạo xong thì dấu của lượt được tắt.
          allOf([
            for (final MapEntry(:key, :value) in row.entries)
              containsPair(key, key == 'audio_stale' ? 0 : value),
          ]),
          reason: table,
        );
      }
      final broken = await newDb.customSelect('PRAGMA foreign_key_check').get();
      expect(broken, isEmpty);
    });
  }

  for (final version in [8, 9]) {
    test('nâng v$version lên v12: bài đã tạo vẫn là đã tạo, giữ nhịp đang dùng; '
        'chưa có mặc định cho bài mới', () async {
      final schema = await verifier.schemaAt(version);
      final model = VoicePack.standard.modelId;
      for (final statement in [
        // Hai bài đã tạo, một bài chưa; cột cài đặt chưa ai dùng.
        for (final (id, settings) in [
          (1, '{}'),
          (2, '{"speed":0.9}'),
          (3, '{}'),
        ])
          'INSERT INTO projects (id, title, type, accent, settings_json, '
              "created_at, updated_at) VALUES ($id, 'P', 'dialogue', 'uk', "
              "'$settings', 1, 1)",
        for (final id in [1, 2, 3]) ...[
          "INSERT INTO characters VALUES ($id, $id, 'Guest', 'bf_emma', 0, 0)",
          "INSERT INTO segments VALUES ($id, $id, $id, 'Hello.', 0, 0, 0)",
        ],
        for (final id in [1, 2])
          'INSERT INTO project_audios (project_id, directory, duration_ms, '
              "model_id, is_stale, created_at) VALUES ($id, 'd$id', 3000, "
              "'$model', 0, 1)",
      ]) {
        schema.rawDatabase.execute(statement);
      }
      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 12);

      final projects = ProjectRepository(db);
      final summaries = await projects.watchAll(activeModelId: model).first;
      expect(
        {for (final s in summaries) s.project.id: s.audioStatus},
        {1: AudioStatus.ready, 2: AudioStatus.ready, 3: AudioStatus.notCreated},
      );
      for (final summary in summaries) {
        final settings = summary.project.settings;
        expect(settings, const LessonSettings());
        expect(settings.speed, 100);
        expect(settings.pauses.sentence, const Duration(milliseconds: 400));
        expect(settings.pauses.turn, const Duration(milliseconds: 800));
        expect(settings.pauses.edge, Duration.zero);
      }
      final audios = ProjectAudioRepository(db);
      final script = (await audios.readScript(1, VoicePack.standard))!;
      expect(await audios.isCurrent(script), isTrue);
      expect(await db.select(db.appSettings).get(), isEmpty);
    });
  }

  test('nâng v10 lên v12: bài đã tạo có tag phải tạo lại đúng lượt có tag, bài '
      'khác và dữ liệu giữ nguyên', () async {
    final schema = await verifier.schemaAt(10);
    final model = VoicePack.standard.modelId;
    const lines = [
      (1, 1, 'Hello.'),
      (2, 1, 'I am {spell:SMITH}.'),
      (3, 1, 'Wait [pause 3'),
      (4, 2, 'Take [note] of {x}.'),
      (5, 3, '[pause 3]'),
    ];
    for (final statement in [
      for (final id in [1, 2, 3]) ...[
        'INSERT INTO projects (id, title, type, accent, created_at, '
            "updated_at) VALUES ($id, 'P', 'dialogue', 'uk', 1, 1)",
        'INSERT INTO characters (id, project_id, name, voice_id, "order", '
            "color_index) VALUES ($id, $id, 'Guest', 'bf_emma', 0, 0)",
      ],
      for (final (id, project, text) in lines)
        'INSERT INTO segments (id, project_id, character_id, "text", "order", '
            'paragraph_index, rendered_speed) '
            "VALUES ($id, $project, $project, '$text', $id, 0, 100)",
      // Bài 3 chưa tạo.
      for (final id in [1, 2])
        'INSERT INTO project_audios (project_id, directory, duration_ms, '
            'model_id, is_stale, created_at, settings_json) '
            "VALUES ($id, 'd$id', 3000, '$model', 0, 1, '{}')",
    ]) {
      schema.rawDatabase.execute(statement);
    }
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 12);

    final summaries = await ProjectRepository(db)
        .watchAll(activeModelId: model)
        .first;
    expect(
      {for (final s in summaries) s.project.id: s.audioStatus},
      {1: AudioStatus.stale, 2: AudioStatus.ready, 3: AudioStatus.notCreated},
    );
    final segments = await db.select(db.segments).get();
    expect([for (final s in segments) (s.id, s.projectId, s.content)], lines);
    expect(
      [
        for (final s in segments)
          if (s.audioStale) s.id,
      ],
      [2, 3],
    );
    expect((await ProjectAudioRepository(db).find(1))!.directory, 'd1');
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
