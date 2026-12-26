import 'package:audio_mix/audio_mix.dart' show LessonPart;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/app_settings_repository.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/data/repositories/voice_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/exam_settings.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/render_script.dart';
import 'package:listening_studio/domain/segment.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:text_prep/text_prep.dart';

import '../../support/test_database.dart';

const _pack = VoicePack.standard;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late ProjectRepository projects;
  late CharacterRepository characters;
  late SegmentRepository segments;
  late VoiceRepository voices;
  late ProjectAudioRepository audios;

  /// Hội thoại ba người, bốn lượt: người 0, 1, 0, 2.
  late int id;
  late List<Character> cast;
  late List<Segment> turns;

  setUp(() async {
    db = openTestDatabase();
    addTearDown(db.close);
    projects = ProjectRepository(db);
    characters = CharacterRepository(db);
    segments = SegmentRepository(db);
    voices = VoiceRepository(db);
    audios = ProjectAudioRepository(db);
    final project = await projects.create(
      title: 'Hotel',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    id = project.id;
    cast = [for (var i = 0; i < 3; i++) await characters.create(projectId: id)];
    for (final (i, speaker) in [0, 1, 0, 2].indexed) {
      await segments.create(
        projectId: id,
        characterId: cast[speaker].id,
        content: 'Line $i.',
      );
    }
    turns = await segments.getByProject(id);
  });

  Future<void> create([int? projectId]) async {
    final script = await audios.readScript(projectId ?? id, _pack);
    expect(
      await audios.save(
        script!,
        directory: 'a',
        duration: const Duration(seconds: 3),
      ),
      isTrue,
    );
  }

  Future<AudioStatus> status({VoicePack? active = _pack, int? of}) async =>
      (await projects.watchAll(activeModelId: active?.modelId).first)
          .firstWhere((s) => s.project.id == (of ?? id))
          .audioStatus;

  Future<List<bool>> marks() async => [
    for (final turn in await segments.getByProject(id)) turn.audioStale,
  ];

  test('bản chụp đủ lượt, đúng thứ tự, chữ gốc và giọng thật sự đọc', () async {
    await segments.move(turns[3].id, 0);
    final script = (await audios.readScript(id, VoicePack.light))!;
    expect(script.title, 'Hotel');
    expect(
      [for (final line in script.lines) line.text],
      ['Line 3.', 'Line 0.', 'Line 1.', 'Line 2.'],
    );
    // Giọng gói Nhẹ, không ai trùng ai, cùng người cùng giọng.
    final spoken = {
      for (final line in script.lines) line.characterId: line.voiceId!,
    };
    expect(spoken.values.toSet(), hasLength(3));
    expect(spoken.values, everyElement(startsWith('expr-voice-')));
    expect(script.lines[1].voiceId, script.lines[3].voiceId);
    expect(await audios.readScript(id + 1, _pack), isNull);
  });

  test(
    'chưa tạo bao giờ thì là chưa tạo, kể cả khi đã sửa và đổi giọng',
    () async {
      await segments.setContent(turns[0].id, 'New.');
      await characters.create(projectId: id);
      expect(await status(), AudioStatus.notCreated);
      await voices.readSpoken(id, _pack);
      await voices.setVoice(id, cast[0].id, 'bm_fable', _pack);
      expect(await status(), AudioStatus.notCreated);
    },
  );

  test('tạo xong thì là đã tạo và tắt dấu của mọi lượt', () async {
    await segments.setContent(turns[1].id, 'New.');
    expect(await marks(), [false, true, false, false]);
    await create();
    expect(await status(), AudioStatus.ready);
    expect(await marks(), [false, false, false, false]);
    final row = (await audios.find(id))!;
    expect((row.directory, row.durationMs), ('a', 3000));
  });

  test('nhớ chỗ nghe dở theo từng bài và đúng bản; tạo lại thì nghe từ đầu; '
      'không đụng tới thời gian sửa', () async {
    final other = await projects.create(
      title: 'Farm',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    await create();
    await create(other.id);
    final edited = (await projects.findById(id))!.updatedAt;
    Future<void> save(String directory, int seconds) => audios.savePosition(
      id,
      directory: directory,
      position: Duration(seconds: seconds),
    );
    Future<int> position(int of) async => (await audios.find(of))!.positionMs;

    await save('a', 2);
    expect(await position(id), 2000);
    expect(await position(other.id), 0);
    // Lần ghi muộn của bản cũ, sau khi bài đã được tạo lại.
    await save('older', 1);
    expect(await position(id), 2000);
    expect((await projects.findById(id))!.updatedAt, edited);
    expect(await status(), AudioStatus.ready);

    await create();
    expect(await position(id), 0);
  });

  test('đổi gói mặc định thì cần tạo lại, đổi về thì lại đúng; '
      'không còn gói nào thì bài đã tạo vẫn dùng được', () async {
    await create();
    expect(await status(active: VoicePack.light), AudioStatus.stale);
    expect(await status(), AudioStatus.ready);
    expect(await status(active: null), AudioStatus.ready);
  });

  /// Mọi cách sửa làm bài nghe khác đi, và lượt nào bị đánh dấu.
  final edits = <String, (Future<void> Function(), List<bool>?)>{
    'sửa chữ': (
      () => segments.setContent(turns[1].id, 'New.'),
      [false, true, false, false],
    ),
    'đổi người nói': (
      () => segments.setSpeaker(turns[2].id, cast[1].id),
      [false, false, true, false],
    ),
    'thêm lượt': (
      () => segments.addTurn(
        projectId: id,
        speakerId: cast[0].id,
        content: 'More.',
      ),
      null,
    ),
    'xoá lượt': (() => segments.delete(turns[1].id), null),
    'đổi chỗ': (() => segments.move(turns[0].id, 2), null),
    'đổi giọng': (
      () => voices.setVoice(id, cast[0].id, 'bm_fable', _pack),
      [true, false, true, false],
    ),
    'đổi vùng giọng': (
      () => voices.setAccent(id, ProjectAccent.us, _pack),
      [true, true, true, true],
    ),
    'xoá nhân vật và chuyển lượt': (
      () => characters.delete(cast[2].id, moveTurnsTo: cast[0].id),
      [false, false, false, true],
    ),
    'xoá nhân vật cùng lượt': (
      () => characters.delete(cast[2].id, deleteTurns: true),
      null,
    ),
    'import thêm': (
      () => segments.importTurns(id, const [
        (speaker: 'Zoe', line: 'Hi.'),
      ], append: true),
      null,
    ),
    'import thay thế': (
      () => segments.importTurns(id, const [
        (speaker: 'Zoe', line: 'Hi.'),
      ], append: false),
      null,
    ),
  };
  for (final MapEntry(key: name, value: (edit, marked)) in edits.entries) {
    test('$name: cần tạo lại', () async {
      await create();
      await edit();
      expect(await status(), AudioStatus.stale);
      if (marked != null) expect(await marks(), marked);
      await create();
      expect(await status(), AudioStatus.ready);
      expect(await marks(), everyElement(isFalse));
    });

    test('$name trong lúc đang tạo: xong vẫn cần tạo lại', () async {
      await create();
      final script = (await audios.readScript(id, _pack))!;
      await edit();
      expect(await audios.isCurrent(script), isFalse);
      await audios.save(script, directory: 'b', duration: Duration.zero);
      expect((await audios.find(id))!.directory, 'b');
      expect(await status(), AudioStatus.stale);
      if (marked != null) expect(await marks(), marked);
    });
  }

  test('xoá người không có lượt mà giọng người còn lại đổi theo: cần tạo lại '
      'đúng lượt của người đó', () async {
    const light = VoicePack.light;
    // Gói Nhẹ đọc Emma bằng Bella và Isabella bằng Luna. Bỏ Emma thì Isabella
    // đọc bằng Bella.
    for (final (i, voice) in ['bf_emma', 'bf_isabella', 'bm_george'].indexed) {
      await characters.update(cast[i].copyWith(voiceId: () => voice));
    }
    await segments.setSpeaker(turns[0].id, cast[1].id);
    await segments.setSpeaker(turns[2].id, cast[2].id);
    Future<void> createLight() async => audios.save(
      (await audios.readScript(id, light))!,
      directory: 'a',
      duration: Duration.zero,
    );
    await createLight();
    final script = (await audios.readScript(id, light))!;
    await characters.delete(cast[0].id);
    expect(await audios.isCurrent(script), isFalse);
    expect(await status(active: light), AudioStatus.stale);
    expect(await marks(), [true, true, false, false]);

    // Gói Chuẩn có đủ các giọng nên không ai đổi.
    final extra = await characters.create(projectId: id, voiceId: 'bf_emma');
    await create();
    await characters.delete(extra.id);
    expect(await status(), AudioStatus.ready);
    expect(await marks(), everyElement(isFalse));
  });

  test('xoá rồi hoàn tác thì cần tạo lại', () async {
    await create();
    await segments.delete(turns[1].id);
    await segments.restore(turns[1], 1);
    expect(await status(), AudioStatus.stale);
  });

  test('việc không đổi điều sẽ nghe thì vẫn là đã tạo', () async {
    await create();
    final script = (await audios.readScript(id, _pack))!;
    await projects.rename(id, 'Hotel 2');
    await characters.rename(cast[0].id, 'Emma');
    await segments.setContent(turns[0].id, turns[0].content);
    await segments.setSpeaker(turns[0].id, cast[0].id);
    await segments.saveDraft(id, (speakerId: null, text: 'typing'));
    await voices.setVoice(
      id,
      cast[0].id,
      (await characters.getByProject(id)).first.voiceId!,
      _pack,
    );
    expect(await status(), AudioStatus.ready);
    expect(await audios.isCurrent(script), isTrue);
    // Nhân vật chưa nói câu nào.
    final extra = await characters.create(projectId: id);
    await voices.assignMissing(id, _pack);
    await characters.delete(extra.id);
    expect(await status(), AudioStatus.ready);
  });

  test('đoạn văn: chỉ lưu lại chữ cũ thì không đổi, sửa một đoạn thì cần tạo '
      'lại', () async {
    final passage = await segments.createPassage(
      title: 'Farm',
      accent: ProjectAccent.uk,
      text: 'One.\n\nTwo.',
    );
    final script = (await audios.readScript(passage.id, _pack))!;
    expect(
      [for (final line in script.lines) (line.characterId, line.voiceId)],
      [(null, 'bf_emma'), (null, 'bf_emma')],
    );
    await create(passage.id);
    await segments.savePassage(passage.id, 'One.\n\nTwo.');
    expect(await status(of: passage.id), AudioStatus.ready);
    for (final text in ['One.\n\nTwo!', 'One.', 'One.\n\nTwo.\n\nThree.']) {
      await segments.savePassage(passage.id, text);
      expect(await status(of: passage.id), AudioStatus.stale, reason: text);
      await create(passage.id);
    }
    expect(await status(), AudioStatus.notCreated);
  });

  test('bài đã xoá thì không ghi; xoá bài thì xoá luôn bản ghi', () async {
    await create();
    final script = (await audios.readScript(id, _pack))!;
    expect(await audios.directories(), {'a'});
    await projects.delete(id);
    expect(await audios.directories(), isEmpty);
    expect(await audios.isCurrent(script), isFalse);
    expect(
      await audios.save(script, directory: 'b', duration: Duration.zero),
      isFalse,
    );
    expect(await audios.directories(), isEmpty);
  });

  group('cách đọc tag', () {
    Future<void> choose(TagOptions tags) async {
      final settings = (await projects.findById(id))!.settings;
      await projects.saveTuning(
        id,
        LessonTuning(settings.copyWith(tags: tags)),
      );
    }

    test(
      'đổi tuỳ chọn: bài có tag nghe khác đi thì phải tạo lại, đổi về thì là '
      'mới; bài không có tag thì không',
      () async {
        await create();
        await choose(const TagOptions(doubleLetters: false));
        expect(await status(), AudioStatus.ready);

        final turn = (await segments.getByProject(id)).first;
        await segments.setContent(turn.id, 'I am {spell:WALLACE}.');
        await choose(const TagOptions());
        await create();
        expect(await status(), AudioStatus.ready);
        final script = (await audios.readScript(id, _pack))!;
        await choose(const TagOptions(zeroAsOh: false));
        expect(await status(), AudioStatus.ready);
        expect(await audios.isCurrent(script), isTrue);
        await choose(const TagOptions(doubleLetters: false));
        expect(await status(), AudioStatus.stale);
        expect(await audios.isCurrent(script), isFalse);
        // Ghép lại không đủ, kể cả khi khoảng nghỉ cũng đổi.
        final settings = (await projects.findById(id))!.settings;
        await projects.saveTuning(
          id,
          LessonTuning(settings.copyWith(turnPauseMs: 3000)),
        );
        final now = (await audios.readScript(id, _pack))!;
        expect(await audios.findForMix(now), isNull);
        await choose(const TagOptions());
        expect(await status(), AudioStatus.needsMix);
      },
    );
  });

  group('nhịp đọc', () {
    Future<void> tune(LessonTuning tuning) async =>
        expect(await projects.saveTuning(id, tuning), isTrue);
    Future<LessonTuning> tuning() async => LessonTuning(
      (await projects.findById(id))!.settings,
      {for (final c in await characters.getByProject(id)) c.id: c.speedOffset},
    );
    Future<List<bool>> needsReading() async {
      final now = await tuning();
      return [
        for (final turn in await segments.getByProject(id))
          turn.needsReading(now.speedOf(turn.characterId)),
      ];
    }

    test(
      'đổi tốc độ chung: mọi lượt cần tạo lại; đổi về thì bài lại là mới',
      () async {
        await create();
        final before = await tuning();
        await tune(before.withSettings(before.settings.copyWith(speed: 85)));
        expect(await status(), AudioStatus.stale);
        expect(await needsReading(), [true, true, true, true]);
        await tune(before);
        expect(await status(), AudioStatus.ready);
        expect(await needsReading(), [false, false, false, false]);
      },
    );

    test(
      'đổi tốc độ một nhân vật: chỉ lượt của người đó cần tạo lại',
      () async {
        await create();
        final before = await tuning();
        await tune(before.withSpeed(cast[0].id, 90));
        expect(await status(), AudioStatus.stale);
        expect(await needsReading(), [true, false, true, false]);
        await create();
        expect(await status(), AudioStatus.ready);
        expect(await needsReading(), [false, false, false, false]);
      },
    );

    test(
      'nhân vật chạm biên thì không cần đọc lại khi tốc độ thật không đổi',
      () async {
        final before = await tuning();
        final slow = before
            .withSpeed(cast[0].id, 85)
            .withSettings(const LessonSettings(speed: 80));
        await tune(slow);
        await create();
        await tune(slow.withSettings(const LessonSettings(speed: 75)));
        expect(await needsReading(), [false, true, false, true]);
      },
    );

    test('đổi khoảng nghỉ: chỉ cần ghép lại; đổi về thì lại mới', () async {
      await create();
      final before = await tuning();
      for (final settings in const [
        LessonSettings(sentencePauseMs: 0),
        LessonSettings(turnPauseMs: 0),
        LessonSettings(edgePauseMs: 5000),
      ]) {
        await tune(before.withSettings(settings));
        expect(await status(), AudioStatus.needsMix);
        expect(await needsReading(), [false, false, false, false]);
        await tune(before);
        expect(await status(), AudioStatus.ready);
      }
    });

    test('sửa chữ rồi đổi tốc độ và đổi về: vẫn cần tạo lại vì chữ', () async {
      await create();
      final before = await tuning();
      await segments.setContent(turns[1].id, 'New.');
      await tune(before.withSettings(const LessonSettings(speed: 85)));
      await tune(before);
      expect(await status(), AudioStatus.stale);
      expect(await needsReading(), [false, true, false, false]);
    });

    test('đổi trong lúc tạo: không thành đã tạo với nhịp cũ; đổi về thì bản '
        'vừa tạo là đúng', () async {
      final before = await tuning();
      for (final (settings, expected) in const [
        (LessonSettings(speed: 85), AudioStatus.stale),
        (LessonSettings(turnPauseMs: 100), AudioStatus.needsMix),
      ]) {
        final script = (await audios.readScript(id, _pack))!;
        await tune(before.withSettings(settings));
        expect(await audios.isCurrent(script), isFalse);
        await audios.save(script, directory: 'a', duration: Duration.zero);
        expect(await status(), expected);
        await tune(before);
        expect(await audios.isCurrent(script), isTrue);
        expect(await status(), AudioStatus.ready);
      }
    });

    test('hoàn tác xoá lượt giữ tốc độ đã đọc', () async {
      await create();
      final before = await tuning();
      await tune(before.withSpeed(cast[1].id, 90));
      final turn = (await segments.getByProject(id))[1];
      await segments.delete(turn.id);
      await segments.restore(turn, 1);
      await tune(before);
      expect(await needsReading(), [false, false, false, false]);
    });

    test(
      'bài đã xoá thì không lưu được; không đụng nhân vật của bài khác',
      () async {
        final other = await projects.create(
          title: 'Farm',
          type: ProjectType.dialogue,
          accent: ProjectAccent.uk,
        );
        await projects.saveTuning(
          other.id,
          LessonTuning(const LessonSettings(), {cast[0].id: 15}),
        );
        expect((await tuning()).speedOffsets[cast[0].id], 0);
        await projects.delete(other.id);
        expect(
          await projects.saveTuning(
            other.id,
            LessonTuning(const LessonSettings()),
          ),
          isFalse,
        );
      },
    );

    test(
      'thời lượng ở Thư viện theo tốc độ từng người và khoảng nghỉ',
      () async {
        Future<Duration> estimate() async =>
            (await projects.watchAll(activeModelId: null).first)
                .single
                .estimatedDuration;
        // Bốn lượt, mỗi lượt 2 từ là 0,8 giây ở 1.0x.
        expect(
          await estimate(),
          const Duration(milliseconds: 4 * 800 + 3 * 800),
        );
        await tune(
          (await tuning())
              .withSettings(
                const LessonSettings(turnPauseMs: 0, edgePauseMs: 1000),
              )
              .withSpeed(cast[0].id, 115),
        );
        expect(
          await estimate(),
          const Duration(milliseconds: 2 * 800 + 2 * 695 + 2 * 1000),
        );
      },
    );

    test(
      'mặc định cho bài mới áp cho mọi cách tạo bài, không đổi bài đã có',
      () async {
        const mine = LessonSettings(speed: 85, sentencePauseMs: 1000);
        await AppSettingsRepository(db).saveLessonDefaults(mine);
        expect((await tuning()).settings, const LessonSettings());
        final passage = await segments.createPassage(
          title: 'Farm',
          accent: ProjectAccent.uk,
          text: 'One.',
        );
        final empty = await projects.create(
          title: 'Hotel',
          type: ProjectType.dialogue,
          accent: ProjectAccent.uk,
        );
        final dialogue = await segments.createDialogue(
          title: 'Imported',
          accent: ProjectAccent.uk,
          turns: const [(speaker: 'Ann', line: 'Hi.')],
        );
        for (final project in [passage, empty, dialogue]) {
          expect(project.settings, mine, reason: project.title);
        }
      },
    );
  });

  group('cấu trúc bài thi', () {
    const on = ExamSettings(enabled: true);
    late ProjectRepository projects;
    late int id;

    setUp(() async {
      projects = ProjectRepository(db);
      final project = await projects.createNumbered(
        titleFor: (n) => 'Bài $n',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      id = project.id;
      final cast = await CharacterRepository(db).getByProject(id);
      for (final character in cast) {
        await SegmentRepository(db)
            .create(projectId: id, characterId: character.id, content: 'Hi.');
      }
    });

    Future<RenderScript> read([VoicePack pack = VoicePack.standard]) async =>
        (await ProjectAudioRepository(db).readScript(id, pack))!;
    Future<void> save() async =>
        ProjectAudioRepository(db)
            .save(await read(), directory: 'a', duration: Duration.zero);
    Future<void> set(ExamSettings exam) =>
        projects.saveTuning(id, LessonTuning(LessonSettings(exam: exam)));
    Future<ProjectSummary> summary() async =>
        (await projects
                .watchAll(activeModelId: VoicePack.standard.modelId)
                .first)
            .firstWhere((s) => s.project.id == id);

    test(
      'bản chụp có câu dẫn đã chốt và giọng người dẫn thuộc gói, không trùng '
      'nhân vật',
      () async {
        await set(on);
        for (final pack in VoicePack.values) {
          final script = await read(pack);
          final exam = script.settings.exam;
          expect(
            exam.texts[LessonPart.intro],
            'You will hear a conversation between two people.',
          );
          expect(findTtsVoice(exam.voiceId!)!.pack, pack);
          expect([
            for (final line in script.lines) line.voiceId,
          ], isNot(contains(exam.voiceId)));
        }
        // Chọn giọng rồi đổi gói: quy đổi, còn lựa chọn gốc thì giữ nguyên.
        await set(on.copyWith(voiceId: 'af_heart'));
        expect((await read()).settings.exam.voiceId, 'af_heart');
        final light = (await read(VoicePack.light)).settings.exam.voiceId!;
        expect(findTtsVoice(light)!.pack, VoicePack.light);
        expect(
          (await projects.findById(id))!.settings.exam.voiceId,
          'af_heart',
        );
      },
    );

    test('nhân vật thêm sau không lấy giọng người dẫn đã chọn', () async {
      final voices = VoiceRepository(db);
      await voices.assignMissing(id, VoicePack.standard);
      // Giọng app sẽ gán cho người thứ ba nếu không có người dẫn.
      final probe = await CharacterRepository(db).create(projectId: id);
      await voices.assignMissing(id, VoicePack.standard);
      Future<String?> voiceOf(int character) async =>
          (await CharacterRepository(db).getByProject(id))
              .firstWhere((c) => c.id == character)
              .voiceId;
      final wanted = (await voiceOf(probe.id))!;
      await CharacterRepository(db).delete(probe.id, deleteTurns: true);
      await set(on.copyWith(voiceId: wanted));
      final third = await CharacterRepository(db).create(projectId: id);
      await voices.assignMissing(id, VoicePack.standard);
      expect(await voiceOf(third.id), isNotNull);
      expect(await voiceOf(third.id), isNot(wanted));
      expect((await read()).settings.exam.voiceId, wanted);

      // Không còn câu dẫn nào thì không giữ chỗ nữa.
      await CharacterRepository(db).delete(third.id, deleteTurns: true);
      var silent = on.copyWith(voiceId: wanted);
      for (final part in announcedParts) {
        silent = silent.withText(part, '');
      }
      await set(silent);
      final fourth = await CharacterRepository(db).create(projectId: id);
      await voices.assignMissing(id, VoicePack.standard);
      expect(await voiceOf(fourth.id), wanted);
    });

    test(
      'thẻ Thư viện: chỉ ghép lại, cần tạo lại, và đổi về thì mới',
      () async {
        await save();
        expect((await summary()).audioStatus, AudioStatus.ready);
        await set(on);
        expect((await summary()).audioStatus, AudioStatus.stale);
        await save();
        expect((await summary()).audioStatus, AudioStatus.ready);
        await set(on.copyWith(plays: 3));
        expect((await summary()).audioStatus, AudioStatus.needsMix);
        await set(on.copyWith(questionSeconds: 60));
        expect((await summary()).audioStatus, AudioStatus.stale);
        await set(on);
        expect((await summary()).audioStatus, AudioStatus.ready);
        // Thêm người thì câu giới thiệu đổi theo, trừ khi giáo viên đã tự viết.
        await CharacterRepository(db).create(projectId: id);
        await VoiceRepository(db).assignMissing(id, VoicePack.standard);
        expect((await summary()).audioStatus, AudioStatus.stale);
      },
    );

    test('đổi cấu trúc trong lúc tạo thì bản chụp không còn đúng', () async {
      await set(on);
      final audios = ProjectAudioRepository(db);
      final script = await read();
      expect(await audios.isCurrent(script), isTrue);
      for (final other in [
        on.copyWith(plays: 3),
        on.copyWith(beep: false),
        on.copyWith(voiceId: 'am_michael'),
        on.withText(LessonPart.again, 'Again.'),
        const ExamSettings(),
      ]) {
        await set(other);
        expect(await audios.isCurrent(script), isFalse);
      }
      await set(on);
      expect(await audios.isCurrent(script), isTrue);
    });

    test(
      'đã xoá gói giọng: chỉ ghép lại được khi không có câu dẫn mới',
      () async {
        final audios = ProjectAudioRepository(db);
        await set(on);
        await save();
        await set(on.copyWith(plays: 3, beep: false));
        expect(await audios.findPackForMix(id), VoicePack.standard);
        await set(on.withText(LessonPart.intro, 'Part two.'));
        expect(await audios.findPackForMix(id), isNull);
      },
    );
  });
}
