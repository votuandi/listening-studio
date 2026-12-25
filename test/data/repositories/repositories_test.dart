import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/audio_cache_repository.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/export_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/pronunciation_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/data/tables.dart';
import 'package:listening_studio/domain/project.dart';

import '../../support/test_database.dart';

final _foreignKeyError = throwsA(
  isA<SqliteException>().having(
    (e) => e.message,
    'message',
    contains('FOREIGN KEY'),
  ),
);

void main() {
  late AppDatabase db;
  var now = DateTime(2026, 12, 14, 8);
  DateTime clock() => now;

  setUp(() {
    now = DateTime(2026, 12, 14, 8);
    db = openTestDatabase();
  });
  tearDown(() => db.close());

  Future<Project> newProject([String title = 'Hotel']) => ProjectRepository(
    db,
    clock: clock,
  ).create(title: title, type: ProjectType.dialogue, accent: Accent.uk);

  group('ProjectRepository', () {
    late ProjectRepository projects;
    setUp(() => projects = ProjectRepository(db, clock: clock));

    test('tạo rồi đọc lại đủ các trường', () async {
      final created = await projects.create(
        title: 'Chợ sáng',
        type: ProjectType.passage,
        accent: Accent.us,
        settingsJson: '{"speed":0.9}',
      );

      final read = (await projects.findById(created.id))!;
      expect(read, created);
      expect(read.title, 'Chợ sáng');
      expect(read.type, ProjectType.passage);
      expect(read.accent, Accent.us);
      expect(read.settingsJson, '{"speed":0.9}');
      expect(read.createdAt, now);
      expect(read.updatedAt, now);
      expect((await newProject()).settingsJson, '{}');
    });

    test('sửa thì đổi thời gian sửa, giữ thời gian tạo và bài khác', () async {
      final created = await newProject();
      final other = await newProject('Khác');
      final createdAt = now;
      now = now.add(const Duration(minutes: 5));

      final edited = created.copyWith(
        title: 'Airport',
        accent: Accent.us,
        settingsJson: '{"repeat":2}',
      );
      expect(await projects.update(edited), isTrue);

      final read = (await projects.findById(created.id))!;
      expect(read.title, 'Airport');
      expect(read.accent, Accent.us);
      expect(read.settingsJson, '{"repeat":2}');
      expect(read.createdAt, createdAt);
      expect(read.updatedAt, now);
      expect(await projects.findById(other.id), other);
    });

    test('danh sách phát lại khi đổi, mới sửa nằm trước', () async {
      final first = await newProject('Một');
      final second = await newProject('Hai');
      final titles = StreamIterator(
        projects.watchAll().map(
          (all) => [for (final p in all) p.project.title],
        ),
      );
      addTearDown(titles.cancel);
      expect(await titles.moveNext(), isTrue);
      expect(titles.current, ['Hai', 'Một']);

      now = now.add(const Duration(minutes: 1));
      await projects.update(first.copyWith(title: 'Một sửa'));
      expect(await titles.moveNext(), isTrue);
      expect(titles.current, ['Một sửa', 'Hai']);

      await projects.delete(second.id);
      expect(await titles.moveNext(), isTrue);
      expect(titles.current, ['Một sửa']);
    });

    test('số nhân vật và số từ đi theo từng bài, phát lại khi lượt thoại '
        'đổi', () async {
      final empty = await newProject('Trống');
      final hotel = await newProject('Hotel');
      final characters = CharacterRepository(db, clock: clock);
      final segments = SegmentRepository(db, clock: clock);
      final guest = await characters.create(projectId: hotel.id, name: 'Guest');
      await characters.create(projectId: hotel.id, name: 'Clerk');
      final line = await segments.create(
        projectId: hotel.id,
        characterId: guest.id,
        content: 'Good morning.',
      );
      await segments.create(projectId: hotel.id, content: 'How are\nyou?');

      final counts = StreamIterator(
        projects.watchAll().map(
          (all) => {
            for (final p in all) p.project.id: (p.characterCount, p.wordCount),
          },
        ),
      );
      addTearDown(counts.cancel);
      expect(await counts.moveNext(), isTrue);
      expect(counts.current, {empty.id: (0, 0), hotel.id: (2, 5)});

      await segments.update(line.copyWith(content: 'Good morning, sir.'));
      expect(await counts.moveNext(), isTrue);
      expect(counts.current[hotel.id], (2, 6));
    });

    test('đánh số bài mới theo số nhỏ nhất chưa dùng', () async {
      Future<Project> add() => projects.createNumbered(
        titleFor: (number) => 'Bài nghe 14/12 – $number',
        type: ProjectType.passage,
        accent: Accent.us,
      );

      final first = await add();
      expect(first.title, 'Bài nghe 14/12 – 1');
      expect(first.type, ProjectType.passage);
      expect((await add()).title, 'Bài nghe 14/12 – 2');
      // Hai lần tạo cùng lúc không được trùng tên.
      final both = await Future.wait([add(), add()]);
      expect(
        {for (final p in both) p.title},
        {'Bài nghe 14/12 – 3', 'Bài nghe 14/12 – 4'},
      );

      await projects.update(first.copyWith(title: 'Hotel'));
      expect((await add()).title, 'Bài nghe 14/12 – 1');
    });

    test('thêm, sửa, xoá nhân vật hay lượt thoại đổi thời gian sửa của đúng '
        'bài đó', () async {
      final project = await newProject();
      final other = await newProject('Khác');
      final characters = CharacterRepository(db, clock: clock);
      final segments = SegmentRepository(db, clock: clock);

      Future<T> expectTouched<T>(Future<T> Function() change) async {
        now = now.add(const Duration(minutes: 1));
        final result = await change();
        expect((await projects.findById(project.id))!.updatedAt, now);
        return result;
      }

      final guest = await expectTouched(
        () => characters.create(projectId: project.id, name: 'Guest'),
      );
      final line = await expectTouched(
        () => segments.create(projectId: project.id, content: 'Hello.'),
      );
      await expectTouched(
        () => characters.update(guest.copyWith(voiceId: () => 'bf_emma')),
      );
      await expectTouched(() => segments.update(line.copyWith(content: 'Hi.')));
      await expectTouched(() => segments.delete(line.id));
      await expectTouched(() => characters.delete(guest.id));

      final edited = now;
      now = now.add(const Duration(minutes: 1));
      expect(await segments.update(line), isFalse);
      expect(await characters.update(guest), isFalse);
      await segments.delete(line.id);
      final read = (await projects.findById(project.id))!;
      expect(read.updatedAt, edited);
      expect(read.createdAt, project.createdAt);
      expect(await projects.findById(other.id), other);
    });

    test('lưu đoạn văn giữ đúng từng ký tự, chỉ ghi đoạn đã đổi', () async {
      final project = await newProject();
      final other = await newProject('Khác');
      final segments = SegmentRepository(db, clock: clock);
      await segments.savePassage(other.id, 'Khác.');

      for (final text in [
        'One.\n\nTwo.\n \n\n  Three.\n\n',
        '\n\nOne.\nHai dòng.\r\n\r\nTwo.',
        ' \n\n',
        'Chợ “sáng” 😀',
        '',
      ]) {
        now = now.add(const Duration(minutes: 1));
        expect(await segments.savePassage(project.id, text), isTrue);
        expect(await segments.readPassage(project.id), text);
        expect((await projects.findById(project.id))!.updatedAt, now);
      }
      expect(await segments.getByProject(project.id), isEmpty);
      expect(await segments.readPassage(other.id), 'Khác.');

      await segments.savePassage(project.id, 'One.\n\nTwo.\n\nThree.');
      final before = await segments.getByProject(project.id);
      expect([for (final s in before) s.paragraphIndex], [0, 1, 2]);
      await segments.savePassage(project.id, 'One.\n\nTwo!\n\nThree.\n\n4');
      final after = await segments.getByProject(project.id);
      expect(
        [for (final s in after.take(3)) s.id],
        [for (final s in before) s.id],
      );
      expect(after[1].content, 'Two!\n\n');
      expect(after.last.paragraphIndex, 3);
    });

    test('đoạn thêm từ nơi khác vẫn cách nhau một dòng trống', () async {
      final project = await newProject();
      final segments = SegmentRepository(db, clock: clock);
      await segments.create(projectId: project.id, content: 'One.');
      await segments.create(projectId: project.id, content: 'Two.\n');
      await segments.create(projectId: project.id, content: 'Three.');
      expect(
        await segments.readPassage(project.id),
        'One.\n\nTwo.\n\n\nThree.',
      );
    });

    test('lưu đoạn văn của bài đã xoá trả về false', () async {
      final project = await newProject();
      await projects.delete(project.id);
      final segments = SegmentRepository(db, clock: clock);
      expect(await segments.savePassage(project.id, 'One.'), isFalse);
      expect(await segments.getByProject(project.id), isEmpty);
    });

    test('sửa bài đã xoá trả về false', () async {
      final project = await newProject();
      await projects.delete(project.id);
      expect(await projects.findById(project.id), isNull);
      expect(await projects.update(project), isFalse);
    });

    test('xoá bài thì xoá theo nhân vật, lượt thoại và lịch sử xuất của đúng '
        'bài đó', () async {
      final characters = CharacterRepository(db);
      final segments = SegmentRepository(db);
      final exports = ExportRepository(db, clock: clock);
      final ids = <int>[];
      for (final title in ['Xoá', 'Giữ']) {
        final project = await newProject(title);
        ids.add(project.id);
        final guest = await characters.create(
          projectId: project.id,
          name: 'Guest',
        );
        await segments.create(
          projectId: project.id,
          characterId: guest.id,
          content: 'Hello.',
        );
        await segments.create(projectId: project.id, content: 'Bye.');
        await exports.create(
          projectId: project.id,
          format: ExportFormat.mp3,
          filePath: '$title.mp3',
          size: 1,
        );
      }

      await projects.delete(ids.first);

      // Đếm cả bảng để bắt bản ghi mồ côi mà repository không trả về.
      expect((await db.select(db.projects).get()).map((p) => p.id), [ids.last]);
      expect((await db.select(db.characters).get()).map((c) => c.projectId), [
        ids.last,
      ]);
      expect((await db.select(db.segments).get()).map((s) => s.projectId), [
        ids.last,
        ids.last,
      ]);
      expect((await db.select(db.exports).get()).map((e) => e.projectId), [
        ids.last,
      ]);
    });
  });

  group('CharacterRepository', () {
    late CharacterRepository characters;
    late int projectId;
    setUp(() async {
      characters = CharacterRepository(db);
      projectId = (await newProject()).id;
    });

    test('tạo nối vào cuối bài, đọc theo thứ tự, sửa, xoá', () async {
      final a = await characters.create(projectId: projectId, name: 'A');
      final b = await characters.create(
        projectId: projectId,
        name: 'B',
        voiceId: 'bf_emma',
      );
      final otherProject = await newProject('Khác');
      final other = await characters.create(
        projectId: otherProject.id,
        name: 'C',
      );
      expect([a.order, b.order, other.order], [0, 1, 0]);
      expect([a.voiceId, b.voiceId], [null, 'bf_emma']);
      expect(await characters.getByProject(projectId), [a, b]);

      final editedA = a.copyWith(name: 'Guest', order: 2);
      final editedB = b.copyWith(voiceId: () => null);
      expect(await characters.update(editedA), isTrue);
      expect(await characters.update(editedB), isTrue);
      expect(await characters.watchByProject(projectId).first, [
        editedB,
        editedA,
      ]);

      await characters.delete(a.id);
      expect(await characters.getByProject(projectId), [editedB]);
      expect(await characters.update(editedA), isFalse);
      expect(await characters.getByProject(otherProject.id), [other]);
    });

    test('không xoá được nhân vật còn lượt thoại', () async {
      final a = await characters.create(projectId: projectId, name: 'A');
      final segments = SegmentRepository(db);
      final line = await segments.create(
        projectId: projectId,
        characterId: a.id,
        content: 'Hello.',
      );
      await expectLater(characters.delete(a.id), _foreignKeyError);

      await segments.delete(line.id);
      await characters.delete(a.id);
      expect(await characters.getByProject(projectId), isEmpty);
    });

    test('không tạo được nhân vật cho bài không tồn tại', () async {
      await expectLater(
        characters.create(projectId: 999, name: 'A'),
        _foreignKeyError,
      );
    });
  });

  test('SegmentRepository: tạo, đọc theo thứ tự, sửa, xoá', () async {
    final segments = SegmentRepository(db);
    final projectId = (await newProject()).id;
    final guest = await CharacterRepository(db)
        .create(projectId: projectId, name: 'Guest');

    // Văn bản gốc phải giữ nguyên từng ký tự.
    const raw = '  Mr. Nguyễn said:\n"It\'s 9:30"…  ';
    final first = await segments.create(projectId: projectId, content: raw);
    final second = await segments.create(
      projectId: projectId,
      characterId: guest.id,
      content: 'Hello.',
      paragraphIndex: 1,
    );
    expect(first.content, raw);
    expect(first.characterId, isNull);
    expect([first.order, second.order], [0, 1]);
    expect([first.paragraphIndex, second.paragraphIndex], [0, 1]);
    expect(await segments.getByProject(projectId), [first, second]);

    final editedFirst = first.copyWith(
      characterId: () => guest.id,
      content: 'Good morning.',
      order: 5,
      paragraphIndex: 3,
    );
    final editedSecond = second.copyWith(characterId: () => null);
    expect(await segments.update(editedFirst), isTrue);
    expect(await segments.update(editedSecond), isTrue);
    expect(await segments.watchByProject(projectId).first, [
      editedSecond,
      editedFirst,
    ]);

    await segments.delete(first.id);
    expect(await segments.getByProject(projectId), [editedSecond]);
    expect(await segments.update(editedFirst), isFalse);
  });

  test('AudioCacheRepository: ghi, tra, ghi đè cùng khoá, xoá', () async {
    final cache = AudioCacheRepository(db, clock: clock);
    Future<AudioCacheEntry> save(String hash, String path, int ms) => cache
        .save(hash: hash, filePath: path, durationMs: ms, modelId: 'kokoro');

    expect(await cache.find('h1'), isNull);
    final first = await save('h1', 'a.wav', 900);
    final other = await save('h2', 'b.wav', 500);
    expect(await cache.find('h1'), first);
    expect(first.createdAt, now);
    expect(first.modelId, 'kokoro');

    now = now.add(const Duration(minutes: 1));
    final replaced = await save('h1', 'c.wav', 950);
    expect(replaced.filePath, 'c.wav');
    expect(replaced.durationMs, 950);
    expect(replaced.createdAt, now);
    expect(await cache.getAll(), unorderedEquals([replaced, other]));

    await cache.delete('h1');
    expect(await cache.getAll(), [other]);
  });

  test('ExportRepository: ghi, đọc mới nhất trước, sửa, xoá', () async {
    final exports = ExportRepository(db, clock: clock);
    final projectId = (await newProject()).id;
    Future<ExportRecord> export(ExportFormat format) => exports.create(
      projectId: projectId,
      format: format,
      filePath: 'hotel.${format.name}',
      size: 2048,
    );

    final mp3 = await export(ExportFormat.mp3);
    now = now.add(const Duration(minutes: 1));
    final wav = await export(ExportFormat.wav);
    expect(mp3.format, ExportFormat.mp3);
    expect(mp3.size, 2048);
    expect(wav.createdAt, now);
    expect(await exports.watchByProject(projectId).first, [wav, mp3]);

    final moved = mp3.copyWith(filePath: 'airport.mp3', size: 4096);
    expect(await exports.update(moved), isTrue);
    expect(await exports.watchByProject(projectId).first, [wav, moved]);

    await exports.delete(wav.id);
    expect(await exports.watchByProject(projectId).first, [moved]);
    expect(await exports.update(wav), isFalse);
  });

  test('PronunciationRepository: thêm, đổi cách đọc, xoá', () async {
    final pronunciations = PronunciationRepository(db);
    Future<Map<String, String>> all() async => {
      for (final p in await pronunciations.watchAll().first)
        p.word: p.replacement,
    };

    await pronunciations.save(word: 'Nguyen', replacement: 'Win');
    await pronunciations.save(word: 'Hue', replacement: 'Hway');
    expect((await all()).keys, ['Hue', 'Nguyen']);

    await pronunciations.save(word: 'Nguyen', replacement: 'Nwin');
    expect(await all(), {'Hue': 'Hway', 'Nguyen': 'Nwin'});

    await pronunciations.delete('Hue');
    expect(await all(), {'Nguyen': 'Nwin'});
  });
}
