import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/data/repositories/voice_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/segment.dart';
import 'package:listening_studio/domain/voice_pack.dart';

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
}
