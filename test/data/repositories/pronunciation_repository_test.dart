import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/pronunciation_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/dictionary_check.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:text_prep/text_prep.dart';

import '../../support/test_database.dart';

ReadingRule rule(String word, String reading, {bool matchCase = false}) =>
    (word: word, reading: reading, matchCase: matchCase);

void main() {
  late AppDatabase db;
  late PronunciationRepository dictionary;
  late ProjectRepository projects;
  late ProjectAudioRepository audios;
  late SegmentRepository segments;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    dictionary = PronunciationRepository(db);
    projects = ProjectRepository(db);
    audios = ProjectAudioRepository(db);
    segments = SegmentRepository(db);
  });

  Future<int> addLesson(String text) async => (await segments.createPassage(
    title: 'P',
    accent: ProjectAccent.uk,
    text: text,
  )).id;

  Future<void> create(int id) => saveFakeAudio(db, id);

  Future<Map<int, AudioStatus>> statuses() async => {
    for (final s
        in await projects
            .watchAll(activeModelId: VoicePack.standard.modelId)
            .first)
      s.project.id: s.audioStatus,
  };

  Future<List<bool>> marks(int id) async => [
    for (final s in await segments.getByProject(id)) s.needsReading(100),
  ];

  Future<List<String>> words() async => [
    for (final rule in await dictionary.getAll())
      '${rule.word}→${rule.reading}${rule.matchCase ? '!' : ''}',
  ];

  test('thêm, sửa, xoá; hai mục trùng từ gốc thì báo', () async {
    await dictionary.save(rule(' Ha   Long ', ' Ha Long  Bay'));
    await dictionary.save(rule('Hue', 'Hway'));
    expect(await words(), unorderedEquals(['Ha Long→Ha Long Bay', 'Hue→Hway']));

    await expectLater(
      dictionary.save(rule('HUE', 'Hoo')),
      throwsA(
        isA<DuplicateWordException>().having(
          (e) => e.existing.reading,
          'existing',
          'Hway',
        ),
      ),
    );
    await expectLater(
      dictionary.save(rule('ha long', 'x'), replacing: 'Hue'),
      throwsA(isA<DuplicateWordException>()),
    );
    expect(await words(), hasLength(2));

    // Sửa chính nó, kể cả chỉ đổi chữ hoa.
    await dictionary.save(
      rule('hue', 'Hoo', matchCase: true),
      replacing: 'Hue',
    );
    expect(await words(), unorderedEquals(['Ha Long→Ha Long Bay', 'hue→Hoo!']));
    await dictionary.save(rule('HUE', 'H', matchCase: true));
    await dictionary.delete('hue');
    expect(await words(), unorderedEquals(['Ha Long→Ha Long Bay', 'HUE→H!']));
  });

  test('đánh dấu đúng câu ở mọi bài đã tạo và đếm câu; đổi về như cũ thì bài '
      'lại là mới', () async {
    final a = await addLesson(
      'Hi Nguyen. Hello.\n\nBye.\n\nNguyen and Nguyen!',
    );
    final b = await addLesson('nguyen');
    final c = await addLesson('Nguyens only. {spell:Nguyen}');
    final d = await addLesson('Nguyen, not created.');
    for (final id in [a, b, c]) {
      await create(id);
    }

    expect(await dictionary.save(rule('Nguyen', 'Win')), 3);
    expect(await statuses(), {
      a: AudioStatus.stale,
      b: AudioStatus.stale,
      c: AudioStatus.ready,
      d: AudioStatus.notCreated,
    });
    expect(await marks(a), [true, false, true]);
    expect(await marks(b), [true]);

    // Tạo lại một bài, rồi sửa mục.
    await create(b);
    expect((await statuses())[b], AudioStatus.ready);
    expect(
      await dictionary.save(rule('Nguyen', 'Nwin'), replacing: 'Nguyen'),
      3,
    );
    expect((await statuses())[b], AudioStatus.stale);

    // Sửa lại như lúc tạo: chỉ bài kia còn cũ.
    expect(
      await dictionary.save(rule('Nguyen', 'Win'), replacing: 'Nguyen'),
      2,
    );
    expect((await statuses())[b], AudioStatus.ready);

    // Phân biệt hoa thường: "nguyen" không còn khớp.
    expect(
      await dictionary.save(
        rule('Nguyen', 'Win', matchCase: true),
        replacing: 'Nguyen',
      ),
      1,
    );
    expect((await statuses())[b], AudioStatus.stale);

    expect(await dictionary.delete('Nguyen'), 0);
    expect((await statuses())[a], AudioStatus.ready);
    expect(await marks(a), [false, false, false]);
    expect((await statuses())[b], AudioStatus.stale);
  });

  test('câu dẫn cũng được đánh dấu, nội dung bài thì không', () async {
    final id = await addLesson('Hello.');
    Future<void> tune(LessonSettings settings) =>
        projects.saveTuning(id, LessonTuning(settings));
    final base = (await projects.findById(id))!.settings;
    final exam = LessonSettings.parse(
      '{"exam":{"enabled":true,"plays":2,'
      '"texts":{"intro":"Welcome to IELTS. Ready?"}}}',
    );
    await tune(exam);
    await create(id);
    expect((await statuses())[id], AudioStatus.ready);

    expect(await dictionary.save(rule('IELTS', 'eye-elts')), 1);
    expect((await statuses())[id], isNot(AudioStatus.ready));
    expect(await marks(id), [false]);
    // Chỉ câu dẫn phải đọc mới, nội dung bài chép từ bản cũ.
    final script = (await audios.readScript(id, VoicePack.standard))!;
    expect(await audios.findForMix(script), isNotNull);
    expect(await audios.findPackForMix(id), isNull);

    // Bỏ câu dẫn đó thì không còn gì phải đọc.
    await tune(base);
    expect(await audios.findPackForMix(id), VoicePack.standard);
    await tune(exam);

    await create(id);
    expect((await statuses())[id], AudioStatus.ready);
    expect(await dictionary.delete('IELTS'), 1);
    expect((await statuses())[id], isNot(AudioStatus.ready));
  });

  test('từ điển đổi trong lúc đang tạo thì bản vừa tạo là bản cũ', () async {
    final id = await addLesson('Hue.\n\nHello.');
    final script = (await audios.readScript(id, VoicePack.standard))!;
    expect(await audios.isCurrent(script), isTrue);
    await dictionary.save(rule('Other', 'x'));
    expect(await audios.isCurrent(script), isTrue);
    await dictionary.save(rule('Hue', 'Hway'));
    expect(await audios.isCurrent(script), isFalse);
    await audios.save(script, directory: 'x', duration: Duration.zero);
    expect((await statuses())[id], AudioStatus.stale);
    expect(await marks(id), [true, false]);
    await dictionary.delete('Hue');
    expect((await statuses())[id], AudioStatus.ready);
  });

  test('bài chỉ đổi khoảng nghỉ mà từ điển cũng đổi thì không chép âm thanh '
      'cũ', () async {
    final id = await addLesson('Hue.');
    await create(id);
    await projects.saveTuning(
      id,
      LessonTuning(const LessonSettings(edgePauseMs: 3000)),
    );
    final script = (await audios.readScript(id, VoicePack.standard))!;
    expect(await audios.findForMix(script), isNotNull);
    await dictionary.save(rule('Hue', 'Hway'));
    final now = (await audios.readScript(id, VoicePack.standard))!;
    expect(await audios.findForMix(now), isNull);
  });

  test('bỏ một lượt rồi đưa lại thì dấu còn nguyên', () async {
    final id = await addLesson('Hue.\n\nHello.');
    await create(id);
    await dictionary.save(rule('Hue', 'Hway'));
    final first = (await segments.getByProject(id)).first;
    await segments.delete(first.id);
    await segments.restore(first, 0);
    expect(await marks(id), [true, false]);
  });

  test('nhập nhiều mục: bỏ qua hoặc ghi đè mục trùng, đếm một lần', () async {
    final id = await addLesson('Hue and Tet. Nguyen.');
    await create(id);
    await dictionary.save(rule('Hue', 'Hway'));
    final incoming = [
      rule('HUE', 'Hoo'),
      rule('Tet', 'Tet holiday'),
      rule('Nguyen', 'Win'),
    ];
    expect(await dictionary.import(incoming, overwrite: false), (
      written: 2,
      sentences: 2,
    ));
    expect(
      await words(),
      unorderedEquals(['Hue→Hway', 'Tet→Tet holiday', 'Nguyen→Win']),
    );
    expect(await dictionary.import(incoming, overwrite: true), (
      written: 1,
      sentences: 1,
    ));
    expect(await dictionary.import(incoming, overwrite: true), (
      written: 0,
      sentences: 0,
    ));
    expect(
      await words(),
      unorderedEquals(['HUE→Hoo', 'Tet→Tet holiday', 'Nguyen→Win']),
    );
  });

  test('nhiều bài dài: so ngoài main isolate, đủ mọi bài', () async {
    final text = List.filled(400, 'Mr. Nguyen saw a boat today. Ok.').join(' ');
    final ids = [for (var i = 0; i < 5; i++) await addLesson(text)];
    for (final id in ids) {
      await create(id);
    }
    expect(await dictionary.save(rule('Nguyen', 'Win')), 2000);
    expect((await statuses()).values.toSet(), {AudioStatus.stale});
    expect(await dictionary.delete('Nguyen'), 0);
    expect((await statuses()).values.toSet(), {AudioStatus.ready});
  });

  test('đọc ra vẫn như cũ thì bài vẫn mới và đếm 0', () async {
    final id = await addLesson('Meet Mr. Smith.');
    await create(id);
    expect(await dictionary.save(rule('Mr.', 'Mister')), 0);
    expect((await statuses())[id], AudioStatus.ready);
    await create(id);
    expect(await dictionary.delete('Mr.'), 0);
    expect((await statuses())[id], AudioStatus.ready);
  });

  test('chỉ đếm câu dẫn đang bật của bài hiện tại; bật lại thì vẫn biết phải '
      'đọc mới', () async {
    final id = await addLesson('Hello.');
    Future<void> intro(String text, {bool enabled = true}) =>
        projects.saveTuning(
          id,
          LessonTuning(
            LessonSettings.parse(
              '{"exam":{"enabled":$enabled,"plays":2,'
              '"texts":{"intro":"$text"}}}',
            ),
          ),
        );
    await intro('Welcome to IELTS.');
    await create(id);
    await intro('Welcome to IELTS.', enabled: false);
    expect(await dictionary.save(rule('IELTS', 'eye-elts')), 0);
    expect((await statuses())[id], AudioStatus.needsMix);
    await intro('Welcome to IELTS.');
    expect((await statuses())[id], AudioStatus.stale);
    expect(await dictionary.delete('IELTS'), 0);
    expect((await statuses())[id], AudioStatus.ready);

    await intro('Welcome to Hue.');
    expect(await dictionary.save(rule('IELTS', 'eye-elts')), 0);
    expect(await dictionary.save(rule('Hue', 'Hway')), 1);
  });

  test('đủ số mục thì không thêm được nữa, từ điển giữ nguyên', () async {
    await dictionary.import([
      for (var i = 0; i < maxDictionaryEntries - 1; i++) rule('w$i', 'x'),
    ], overwrite: false);
    final isFull = throwsA(isA<DictionaryFullException>());
    await expectLater(
      dictionary.import([
        rule('w0', 'y'),
        rule('a', 'x'),
        rule('b', 'x'),
      ], overwrite: true),
      isFull,
    );
    expect(await words(), hasLength(maxDictionaryEntries - 1));
    expect(await words(), isNot(contains('w0→y')));
    await dictionary.save(rule('a', 'x'));
    await expectLater(dictionary.save(rule('b', 'x')), isFull);
    await dictionary.save(rule('b', 'x'), replacing: 'a');
    expect(await words(), hasLength(maxDictionaryEntries));
  });
}
