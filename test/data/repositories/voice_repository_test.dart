import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/data/repositories/voice_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late ProjectRepository projects;
  late CharacterRepository characters;
  late SegmentRepository segments;
  late VoiceRepository voices;
  const pack = VoicePack.standard;
  final created = DateTime(2026, 1, 1);
  final edited = DateTime(2026, 1, 2);

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    projects = ProjectRepository(db, clock: () => created);
    characters = CharacterRepository(db, clock: () => created);
    segments = SegmentRepository(db, clock: () => created);
    voices = VoiceRepository(db, clock: () => edited);
  });

  /// Hội thoại có mỗi người một lượt.
  Future<(int, List<Character>)> dialogue(List<String?> ids) async {
    final project = await projects.create(
      title: 'Hotel',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    final cast = [
      for (final id in ids)
        await characters.create(projectId: project.id, voiceId: id),
    ];
    for (final character in cast) {
      await segments.create(
        projectId: project.id,
        characterId: character.id,
        content: 'Hello.',
      );
    }
    return (project.id, cast);
  }

  Future<List<String?>> assigned(int id) async => [
    for (final c in await characters.getByProject(id)) c.voiceId,
  ];
  Future<List<bool>> stale(int id) async => [
    for (final s in await segments.getByProject(id)) s.audioStale,
  ];

  test(
    'gán lần đầu: không đánh dấu cần tạo lại, không đổi thời gian sửa',
    () async {
      final (id, _) = await dialogue([null, null, null]);
      await voices.assignMissing(id, pack);
      expect(await assigned(id), ['bf_emma', 'bm_george', 'bf_isabella']);
      expect(await stale(id), [false, false, false]);
      expect((await projects.findById(id))!.updatedAt, created);
    },
  );

  test('đổi giọng một người: chỉ lượt của người đó, chỉ bài đó', () async {
    final (id, cast) = await dialogue(['bf_emma', 'bm_george']);
    final (other, _) = await dialogue(['bf_emma', 'bm_george']);
    expect(await voices.setVoice(id, cast[1].id, 'bm_fable', pack), isTrue);
    expect(await assigned(id), ['bf_emma', 'bm_fable']);
    expect(await stale(id), [false, true]);
    expect((await projects.findById(id))!.updatedAt, edited);
    expect(await assigned(other), ['bf_emma', 'bm_george']);
    expect(await stale(other), [false, false]);
    final summaries = await projects.watchAll().first;
    expect(
      {for (final s in summaries) s.project.id: s.audioStatus},
      // Chưa tạo lần nào thì không gọi là cần tạo lại.
      {id: AudioStatus.notCreated, other: AudioStatus.notCreated},
    );
  });

  test(
    'không cho trùng giọng người khác; người không còn thì bỏ qua',
    () async {
      final (id, cast) = await dialogue(['bf_emma', 'bm_george', 'bm_fable']);
      expect(await voices.setVoice(id, cast[0].id, 'bm_george', pack), isFalse);
      await characters.delete(cast[0].id, deleteTurns: true);
      expect(await voices.setVoice(id, cast[0].id, 'af_heart', pack), isFalse);
      expect(await voices.setVoice(id + 1, null, 'af_heart', pack), isFalse);
      expect(await assigned(id), ['bm_george', 'bm_fable']);
      expect(await stale(id), [false, false]);
    },
  );

  test('đổi vùng cả bài: chỉ người đổi giọng mới cần tạo lại', () async {
    final (id, _) = await dialogue(['bf_emma', 'am_puck']);
    expect(await voices.setAccent(id, ProjectAccent.us, pack), isTrue);
    expect((await projects.findById(id))!.accent, ProjectAccent.us);
    expect(await assigned(id), ['af_heart', 'am_puck']);
    expect(await stale(id), [true, false]);

    expect(await voices.setAccent(id, ProjectAccent.mixed, pack), isTrue);
    expect((await projects.findById(id))!.accent, ProjectAccent.mixed);
  });

  test('đổi giọng làm người khác đọc giọng khác ở gói này: người đó cũng cần '
      'tạo lại, giọng đã gán giữ nguyên', () async {
    // Gói Nhẹ đọc Emma bằng Bella và Isabella bằng Luna. Emma bỏ Bella thì
    // Isabella được quy đổi sang Bella.
    final (id, cast) = await dialogue(['bf_emma', 'bf_isabella', 'bm_george']);
    const light = VoicePack.light;
    expect(
      await voices.setVoice(id, cast[0].id, 'expr-voice-5-f', light),
      isTrue,
    );
    expect(await assigned(id), ['expr-voice-5-f', 'bf_isabella', 'bm_george']);
    expect(await stale(id), [true, true, false]);
  });

  test('đoạn văn: gán, đổi giọng người đọc, đánh dấu mọi đoạn', () async {
    final project = await segments.createPassage(
      title: 'Farm',
      accent: ProjectAccent.us,
      text: 'One.\n\nTwo.',
    );
    final id = project.id;
    Future<String?> voice() async => (await projects.findById(id))!.voiceId;
    await voices.assignMissing(id, pack);
    expect(await voice(), 'af_heart');
    expect(await stale(id), [false, false]);
    expect(await voices.setVoice(id, null, 'am_puck', pack), isTrue);
    expect(await voice(), 'am_puck');
    expect(await stale(id), [true, true]);
    // Sửa chữ rồi tự lưu vẫn giữ dấu và giữ giọng.
    await segments.savePassage(id, 'One more.\n\nTwo.');
    await projects.rename(id, 'My farm');
    expect(await stale(id), [true, true]);
    expect(await voice(), 'am_puck');
  });

  test('đổi tiêu đề không ghi đè vùng giọng; hoàn tác xoá giữ dấu', () async {
    final (id, cast) = await dialogue(['bf_emma', 'bm_george']);
    await voices.setAccent(id, ProjectAccent.us, pack);
    expect(await projects.rename(id, 'New'), isTrue);
    expect(await projects.rename(id + 1, 'New'), isFalse);
    final project = (await projects.findById(id))!;
    expect((project.title, project.accent), ('New', ProjectAccent.us));

    final turn = (await segments.getByProject(id)).first;
    await segments.delete(turn.id);
    await segments.restore(turn, 0);
    expect(await stale(id), [true, true]);
    expect(cast, hasLength(2));
  });
}
