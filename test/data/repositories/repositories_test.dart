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
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/dialogue.dart';
import 'package:listening_studio/domain/dialogue_import.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/segment.dart';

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
  ).create(title: title, type: ProjectType.dialogue, accent: ProjectAccent.uk);

  group('import hội thoại', () {
    late SegmentRepository segments;
    late CharacterRepository characters;
    late Project project;
    setUp(() async {
      segments = SegmentRepository(db, clock: clock);
      characters = CharacterRepository(db, clock: clock);
      project = await newProject();
      for (final (name, voice) in [('Tom', 'v1'), ('Guest', 'v2')]) {
        final speaker = await characters.create(
          projectId: project.id,
          name: name,
          voiceId: voice,
        );
        await segments.addTurn(
          projectId: project.id,
          speakerId: speaker.id,
          content: 'Old $name',
        );
      }
      await segments.saveDraft(project.id, (speakerId: null, text: 'Dở'));
    });

    Future<List<(String, String?, int)>> cast() async => [
      for (final c in await characters.getByProject(project.id))
        (c.name, c.voiceId, c.colorIndex),
    ];
    Future<List<(String, String, int)>> lines() async {
      final names = {
        for (final c in await characters.getByProject(project.id)) c.id: c.name,
      };
      return [
        for (final s in await segments.getByProject(project.id))
          (names[s.characterId]!, s.content, s.order),
      ];
    }

    const turns = [
      (speaker: 'Manager', line: 'Hello.'),
      (speaker: 'guest', line: 'Hi.'),
      (speaker: 'Manager', line: 'Bye.'),
    ];

    test(
      'thay thế: chỉ còn nhân vật trong file, trùng tên giữ giọng',
      () async {
        now = now.add(const Duration(minutes: 1));
        await segments.importTurns(project.id, turns, append: false);
        expect(await cast(), [('Manager', null, 0), ('guest', 'v2', 1)]);
        expect(await lines(), [
          ('Manager', 'Hello.', 0),
          ('guest', 'Hi.', 1),
          ('Manager', 'Bye.', 2),
        ]);
        expect((await segments.readDraft(project.id)).text, 'Dở');
        final saved = await ProjectRepository(db).findById(project.id);
        expect(saved!.updatedAt, now);
      },
    );

    test('chèn vào cuối: giữ lượt và nhân vật cũ', () async {
      await segments.importTurns(project.id, turns, append: true);
      expect(await cast(), [
        ('Tom', 'v1', 0),
        ('Guest', 'v2', 1),
        ('Manager', null, 2),
      ]);
      expect(await lines(), [
        ('Tom', 'Old Tom', 0),
        ('Guest', 'Old Guest', 1),
        ('Manager', 'Hello.', 2),
        ('Guest', 'Hi.', 3),
        ('Manager', 'Bye.', 4),
      ]);
    });

    test('quá bốn nhân vật hay lỗi giữa chừng: bài không đổi', () async {
      final before = [await cast(), await lines()];
      Future<void> fails(List<ImportedTurn> turns, bool append, Object error) =>
          expectLater(
            segments.importTurns(project.id, turns, append: append),
            throwsA(error),
          );
      final five = [
        for (final name in ['A', 'B', 'C', 'D', 'E'])
          (speaker: name, line: 'x'),
      ];
      await fails(five, false, isA<CharacterException>());
      await fails(five.take(3).toList(), true, isA<CharacterException>());
      await db.customStatement(
        "CREATE TRIGGER fail BEFORE INSERT ON segments WHEN NEW.text = 'Bye.' "
        "BEGIN SELECT RAISE(ABORT, 'x'); END",
      );
      await fails(turns, false, isA<SqliteException>());
      expect([await cast(), await lines()], before);
      expect((await segments.readDraft(project.id)).text, 'Dở');
    });

    test('tạo bài mới: một người nói thì thêm người thứ hai', () async {
      final created = await segments.createDialogue(
        title: 'File',
        accent: ProjectAccent.us,
        turns: [(speaker: 'Tom', line: 'Hi.')],
      );
      expect(created.type, ProjectType.dialogue);
      final cast = await characters.getByProject(created.id);
      expect([for (final c in cast) c.name], ['Tom', 'B']);
      await expectLater(
        segments.createDialogue(
          title: 'Hỏng',
          accent: ProjectAccent.us,
          turns: [
            for (final name in ['A', 'B', 'C', 'D', 'E'])
              (speaker: name, line: 'x'),
          ],
        ),
        throwsA(isA<CharacterException>()),
      );
      final titles = await db.select(db.projects).map((p) => p.title).get();
      expect(titles, ['Hotel', 'File']);
    });

    test('5.000 lượt', () async {
      await segments.importTurns(project.id, [
        for (var i = 0; i < 5000; i++) (speaker: 'P${i % 4}', line: 'Line $i'),
      ], append: false);
      expect(await lines(), hasLength(5000));
    });
  });

  group('ProjectRepository', () {
    late ProjectRepository projects;
    setUp(() => projects = ProjectRepository(db, clock: clock));

    test('tạo rồi đọc lại đủ các trường', () async {
      final created = await projects.create(
        title: 'Chợ sáng',
        type: ProjectType.passage,
        accent: ProjectAccent.us,
        settingsJson: '{"speed":0.9}',
      );

      final read = (await projects.findById(created.id))!;
      expect(read, created);
      expect(read.title, 'Chợ sáng');
      expect(read.type, ProjectType.passage);
      expect(read.accent, ProjectAccent.us);
      expect(read.settingsJson, '{"speed":0.9}');
      expect(read.createdAt, now);
      expect(read.updatedAt, now);
      // Không truyền thì ghi hẳn nhịp chuẩn vào bài.
      expect(
        (await newProject()).settingsJson,
        const LessonSettings().toJson(),
      );
    });

    test('sửa thì đổi thời gian sửa, giữ thời gian tạo và bài khác', () async {
      final created = await newProject();
      final other = await newProject('Khác');
      final createdAt = now;
      now = now.add(const Duration(minutes: 5));

      final edited = created.copyWith(
        title: 'Airport',
        accent: ProjectAccent.us,
        settingsJson: '{"repeat":2}',
      );
      expect(await projects.update(edited), isTrue);

      final read = (await projects.findById(created.id))!;
      expect(read.title, 'Airport');
      expect(read.accent, ProjectAccent.us);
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

    test(
      'hội thoại mới có sẵn hai nhân vật A và B, đoạn văn thì không',
      () async {
        Future<List<(String, int)>> cast(ProjectType type) async {
          final project = await projects.createNumbered(
            titleFor: (number) => 'Bài $number',
            type: type,
            accent: ProjectAccent.us,
          );
          return [
            for (final c in await CharacterRepository(
              db,
            ).getByProject(project.id))
              (c.name, c.colorIndex),
          ];
        }

        expect(await cast(ProjectType.dialogue), [('A', 0), ('B', 1)]);
        expect(await cast(ProjectType.passage), isEmpty);
      },
    );

    test('đánh số bài mới theo số nhỏ nhất chưa dùng', () async {
      Future<Project> add() => projects.createNumbered(
        titleFor: (number) => 'Bài nghe 14/12 – $number',
        type: ProjectType.passage,
        accent: ProjectAccent.us,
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
      for (var i = 0; i < 2; i++) {
        await expectTouched(() => characters.create(projectId: project.id));
      }
      await expectTouched(() => characters.rename(guest.id, 'Clerk'));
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

      final c = await characters.create(projectId: projectId, name: 'C');
      final editedA = a.copyWith(name: 'Guest', order: 3);
      final editedB = b.copyWith(voiceId: () => null);
      expect(await characters.update(editedA), isTrue);
      expect(await characters.update(editedB), isTrue);
      expect(await characters.watchByProject(projectId).first, [
        editedB,
        c,
        editedA,
      ]);

      await characters.delete(a.id);
      expect(await characters.getByProject(projectId), [editedB, c]);
      expect(await characters.update(editedA), isFalse);
      expect(await characters.rename(a.id, 'Guest'), isFalse);
      expect(await characters.getByProject(otherProject.id), [other]);
    });

    Future<List<Character>> addCharacters(int count) async => [
      for (var i = 0; i < count; i++)
        await characters.create(projectId: projectId),
    ];

    Matcher fails(CharacterProblem problem) => throwsA(
      isA<CharacterException>().having((e) => e.problem, 'problem', problem),
    );

    test('không chọn cách xử lý lượt thoại thì không xoá gì', () async {
      final [a, b, c] = await addCharacters(3);
      final segments = SegmentRepository(db);
      final line = await segments.create(
        projectId: projectId,
        characterId: a.id,
        content: 'Hello.',
      );
      await expectLater(characters.delete(a.id), _foreignKeyError);
      expect(await characters.getByProject(projectId), [a, b, c]);
      expect(await segments.getByProject(projectId), [line]);

      await segments.delete(line.id);
      await characters.delete(a.id);
      expect(await characters.getByProject(projectId), [b, c]);
    });

    test('xoá và chuyển lượt cho nhân vật khác: giữ đủ lượt, đúng thứ tự; '
        'xoá luôn thì chỉ mất lượt của nhân vật đó', () async {
      final [a, b, c, d] = await addCharacters(4);
      final segments = SegmentRepository(db);
      for (final (i, speaker) in [a, c, b, c, d, c].indexed) {
        await segments.create(
          projectId: projectId,
          characterId: speaker.id,
          content: 'Line $i',
        );
      }
      final otherProject = await newProject('Khác');
      final outsider = await characters.create(projectId: otherProject.id);

      Future<List<(String, int?)>> lines() async => [
        for (final s in await segments.getByProject(projectId))
          (s.content, s.characterId),
      ];
      final before = await lines();
      for (final target in [c.id, outsider.id, 999]) {
        await expectLater(
          characters.delete(c.id, moveTurnsTo: target),
          throwsArgumentError,
        );
      }
      expect(await lines(), before);
      expect(await characters.getByProject(projectId), [a, b, c, d]);

      await characters.delete(c.id, moveTurnsTo: d.id);
      expect(await characters.getByProject(projectId), [a, b, d]);
      expect(await lines(), [
        ('Line 0', a.id),
        ('Line 1', d.id),
        ('Line 2', b.id),
        ('Line 3', d.id),
        ('Line 4', d.id),
        ('Line 5', d.id),
      ]);

      await characters.delete(d.id, deleteTurns: true);
      expect(await characters.getByProject(projectId), [a, b]);
      expect(await lines(), [('Line 0', a.id), ('Line 2', b.id)]);
    });

    test('hỏng giữa chừng khi xoá thì lượt thoại vẫn như cũ', () async {
      final [a, _, c] = await addCharacters(3);
      final segments = SegmentRepository(db);
      final line = await segments.create(
        projectId: projectId,
        characterId: c.id,
        content: 'Hello.',
      );
      await db.customStatement(
        'CREATE TRIGGER broken BEFORE DELETE ON characters '
        "BEGIN SELECT RAISE(ABORT, 'x'); END",
      );
      await expectLater(
        characters.delete(c.id, moveTurnsTo: a.id),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        characters.delete(c.id, deleteTurns: true),
        throwsA(isA<Exception>()),
      );
      expect(await segments.getByProject(projectId), [line]);
    });

    test('tối đa 4 nhân vật, tối thiểu 2', () async {
      final [a, b, c, d] = await addCharacters(4);
      await expectLater(
        characters.create(projectId: projectId, name: 'E'),
        fails(CharacterProblem.tooMany),
      );
      await characters.delete(d.id);
      await characters.delete(c.id);
      await expectLater(
        characters.delete(b.id, deleteTurns: true),
        fails(CharacterProblem.tooFew),
      );
      expect(await characters.getByProject(projectId), [a, b]);
    });

    test('màu giữ nguyên khi nhân vật khác bị xoá, nhân vật mới lấy màu còn '
        'trống', () async {
      final [a, b, c] = await addCharacters(3);
      expect([a.name, b.name, c.name], ['A', 'B', 'C']);
      expect([a.colorIndex, b.colorIndex, c.colorIndex], [0, 1, 2]);

      await characters.delete(a.id);
      await characters.rename(b.id, 'Guest');
      final [guest, stillC] = await characters.getByProject(projectId);
      expect((guest.name, guest.colorIndex), ('Guest', 1));
      expect(stillC, c);

      final again = await characters.create(projectId: projectId);
      expect((again.name, again.colorIndex), ('A', 0));
      expect(again.order, greaterThan(c.order));
      final last = await characters.create(projectId: projectId);
      expect((last.name, last.colorIndex), ('D', 3));
    });

    test('tên mặc định bỏ qua chữ đã có người dùng', () async {
      final [a, _] = await addCharacters(2);
      await characters.rename(a.id, 'c');
      expect((await characters.create(projectId: projectId)).name, 'A');
    });

    test('đổi tên giữ giọng và lượt thoại; tên hỏng thì không lưu', () async {
      final [a, b] = await addCharacters(2);
      await characters.update(a.copyWith(voiceId: () => 'bf_emma'));
      expect(await characters.rename(a.id, '  Hotel   clerk '), isTrue);
      final [clerk, _] = await characters.getByProject(projectId);
      expect(clerk, a.copyWith(name: 'Hotel clerk', voiceId: () => 'bf_emma'));

      for (final (name, problem) in [
        ('HOTEL CLERK', CharacterProblem.duplicateName),
        (' ', CharacterProblem.emptyName),
        ('x' * 31, CharacterProblem.nameTooLong),
      ]) {
        await expectLater(characters.rename(b.id, name), fails(problem));
        await expectLater(
          characters.update(b.copyWith(name: name)),
          fails(problem),
        );
        await expectLater(
          characters.create(projectId: projectId, name: name),
          fails(problem),
        );
      }
      expect(await characters.getByProject(projectId), [clerk, b]);

      // Đổi hoa thường của chính mình thì được.
      expect(await characters.rename(a.id, 'hotel clerk'), isTrue);
      // Bài khác dùng lại tên được.
      final other = await newProject('Khác');
      await characters.create(projectId: other.id, name: 'hotel clerk');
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
      audioStale: true,
    );
    final editedSecond = second.copyWith(
      characterId: () => null,
      audioStale: true,
    );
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

  group('Lượt thoại', () {
    late SegmentRepository segments;
    late CharacterRepository characters;
    late int projectId;
    late List<Character> cast;

    setUp(() async {
      segments = SegmentRepository(db, clock: clock);
      characters = CharacterRepository(db, clock: clock);
      projectId = (await newProject()).id;
      cast = [
        for (final name in ['A', 'B', 'C'])
          await characters.create(projectId: projectId, name: name),
      ];
    });

    Future<List<Segment>> addTurns(int count) async => [
      for (var i = 0; i < count; i++)
        await segments.addTurn(
          projectId: projectId,
          speakerId: cast[i % 3].id,
          content: '$i',
        ),
    ];
    Future<String> order() async =>
        [for (final s in await segments.getByProject(projectId)) s.content]
            .join();

    test('đổi chỗ mọi cặp vị trí, không đụng bài khác', () async {
      final otherId = (await newProject('Farm')).id;
      await segments.create(projectId: otherId, content: 'other');
      final before = await segments.getByProject(otherId);
      final turns = await addTurns(4);
      for (var from = 0; from < 4; from++) {
        for (var to = 0; to < 4; to++) {
          final expected = (await order()).split('');
          final moved = expected.removeAt(from);
          expected.insert(to, moved);
          await segments.move(turns[int.parse(moved)].id, to);
          expect(await order(), expected.join(), reason: '$from → $to');
        }
      }
      expect(await segments.getByProject(otherId), before);
      await segments.move(999, 0);
    });

    test('xoá rồi hoàn tác: về đúng chỗ, kể cả khi đã thêm hoặc đổi chỗ '
        'lượt khác', () async {
      final turns = await addTurns(4);
      await segments.delete(turns[1].id);
      await segments.restore(turns[1], 1);
      expect(await segments.getByProject(projectId), turns);

      await segments.delete(turns[1].id);
      await segments.addTurn(
        projectId: projectId,
        speakerId: cast.first.id,
        content: '4',
      );
      await segments.move(turns[3].id, 0);
      expect(await order(), '3024');
      await segments.restore(turns[1], 1);
      expect(await order(), '31024');
    });

    test(
      'hoàn tác sau khi người nói đã bị xoá thì lượt về nhân vật đầu',
      () async {
        final turns = await addTurns(3);
        await segments.delete(turns[2].id);
        await characters.delete(cast[2].id);
        await segments.restore(turns[2], 2);
        final restored = (await segments.getByProject(projectId)).last;
        expect((restored.content, restored.characterId), ('2', cast.first.id));
      },
    );

    test('hoàn tác khi bài đã bị xoá thì không làm gì', () async {
      final turns = await addTurns(1);
      await ProjectRepository(db).delete(projectId);
      await segments.restore(turns.single, 0);
      expect(await segments.getByProject(projectId), isEmpty);
    });

    test(
      'sửa chữ, đổi người nói không ghi đè nhau và đổi thời gian sửa',
      () async {
        final turn = (await addTurns(1)).single;
        now = now.add(const Duration(minutes: 5));
        expect(await segments.setSpeaker(turn.id, cast[1].id), isTrue);
        expect(await segments.setContent(turn.id, 'Hi.'), isTrue);
        expect(await segments.getByProject(projectId), [
          turn.copyWith(
            characterId: () => cast[1].id,
            content: 'Hi.',
            audioStale: true,
          ),
        ]);
        final project = await ProjectRepository(db).findById(projectId);
        expect(project!.updatedAt, now);
        await segments.delete(turn.id);
        expect(await segments.setContent(turn.id, 'x'), isFalse);
        expect(await segments.setSpeaker(turn.id, cast[1].id), isFalse);
      },
    );

    test(
      'lượt gõ dở: lưu, ghi đè, không tính vào bài, trống thì xoá',
      () async {
        expect(await segments.readDraft(projectId), emptyTurnDraft);
        final draft = (speakerId: cast[1].id, text: ' Hello th');
        expect(await segments.saveDraft(projectId, draft), isTrue);
        expect(await segments.readDraft(projectId), draft);
        const second = (speakerId: null, text: 'Hello there');
        await segments.saveDraft(projectId, second);
        expect(await segments.readDraft(projectId), second);
        expect(await segments.getByProject(projectId), isEmpty);
        final summary = (await ProjectRepository(db).watchAll().first).single;
        expect(summary.wordCount, 0);

        await segments.saveDraft(projectId, (speakerId: cast[1].id, text: ' '));
        expect(await segments.readDraft(projectId), emptyTurnDraft);
        expect(await segments.saveDraft(999, second), isFalse);
      },
    );

    test('người được chọn cho lượt gõ dở bị xoá thì chữ vẫn còn', () async {
      final draft = (speakerId: cast[2].id, text: 'Hello');
      await segments.saveDraft(projectId, draft);
      await characters.delete(cast[2].id);
      const kept = (speakerId: null, text: 'Hello');
      expect(await segments.readDraft(projectId), kept);
      expect(await segments.saveDraft(projectId, draft), isTrue);
      expect(await segments.readDraft(projectId), kept);
    });

    test(
      'thêm lượt thì bỏ bản gõ dở; không thêm được thì bản đó còn',
      () async {
        const draft = (speakerId: null, text: 'Hello');
        await segments.saveDraft(projectId, draft);
        await expectLater(
          segments.addTurn(projectId: projectId, speakerId: 999, content: 'x'),
          _foreignKeyError,
        );
        expect(await segments.readDraft(projectId), draft);
        await addTurns(1);
        expect(await segments.readDraft(projectId), emptyTurnDraft);
      },
    );
  });

  test('AudioCacheRepository: ghi, tra, ghi đè cùng khoá, xoá', () async {
    final cache = AudioCacheRepository(db, clock: clock);
    Future<AudioCacheEntry> save(String hash, String path, int ms) =>
        cache.save(
          hash: hash,
          filePath: path,
          durationMs: ms,
          modelId: 'kokoro',
          unknownWords: const ['"Zorblax"', '你好'],
        );
    // So từng giá trị, vì hai danh sách từ lạ không bao giờ == nhau.
    List<Object?> values(Iterable<AudioCacheEntry?> entries) => [
      for (final entry in entries) entry?.toJson(),
    ];

    expect(await cache.find('h1'), isNull);
    final first = await save('h1', 'a.wav', 900);
    final other = await save('h2', 'b.wav', 500);
    expect(values([await cache.find('h1')]), values([first]));
    expect(first.unknownWords, ['"Zorblax"', '你好']);
    expect(first.createdAt, now);
    expect(first.modelId, 'kokoro');

    now = now.add(const Duration(minutes: 1));
    final replaced = await save('h1', 'c.wav', 950);
    expect(replaced.filePath, 'c.wav');
    expect(replaced.durationMs, 950);
    expect(replaced.createdAt, now);
    expect(
      values(await cache.getAll()),
      unorderedEquals(values([replaced, other])),
    );

    await cache.delete(['h1']);
    expect(values(await cache.getAll()), values([other]));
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
