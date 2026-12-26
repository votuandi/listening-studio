import 'package:drift/drift.dart';

import '../../core/tts/tts_voices.dart';
import '../../core/tts/voice_assignment.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../domain/voice_pack.dart';
import '../database.dart';
import 'character_repository.dart';
import 'project_repository.dart';

/// Giọng đã gán của một bài: id nhân vật → giọng. Đoạn văn chỉ có một người
/// đọc, id là null.
typedef VoiceCast = Map<int?, String?>;

/// Gán giọng cho nhân vật và người đọc của đoạn văn. `pack` là gói đang dùng để
/// đọc.
class VoiceRepository {
  VoiceRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Gán giọng cho người chưa có, theo [assignVoices]. Đây là việc của app nên
  /// không tính là giáo viên vừa sửa bài.
  Future<void> assignMissing(int projectId, VoicePack pack) =>
      _db.transaction(() async {
        final (project, cast) = await _read(projectId);
        if (project == null) return;
        // Nhân vật mới không lấy mất giọng người dẫn giáo viên đã chọn.
        const announcer = -1;
        final exam = project.settings.exam;
        final voices = assignVoices(
          {...cast, if (exam.enabled) announcer: ?exam.voiceId},
          project.accent,
          pack,
        )..remove(announcer);
        await _write(projectId, cast, voices, pack);
      });

  /// Đổi giọng của một người; [characterId] là null với đoạn văn. Trả về false
  /// khi người đó không còn hoặc giọng đã có người khác trong bài dùng.
  Future<bool> setVoice(
    int projectId,
    int? characterId,
    String voiceId,
    VoicePack pack,
  ) => _db.transaction(() async {
    final (project, cast) = await _read(projectId);
    if (project == null || !cast.containsKey(characterId)) return false;
    if (cast[characterId] == voiceId) return true;
    if (cast.containsValue(voiceId)) return false;
    await _write(projectId, cast, {...cast, characterId: voiceId}, pack);
    await touchProject(_db, projectId, _clock());
    return true;
  });

  /// Đổi vùng giọng của cả bài và gán lại giọng tương đương. Trả về false khi
  /// bài không còn.
  Future<bool> setAccent(int projectId, ProjectAccent accent, VoicePack pack) =>
      _db.transaction(() async {
        final (project, cast) = await _read(projectId);
        if (project == null) return false;
        await (_db.update(_db.projects)..where((p) => p.id.equals(projectId)))
            .write(ProjectsCompanion(accent: Value(accent)));
        await _write(
          projectId,
          cast,
          assignVoices(cast, accent, pack, reassign: true),
          pack,
        );
        await touchProject(_db, projectId, _clock());
        return true;
      });

  /// Bài, giọng thật sự đọc cho từng người với [pack] và bản chốt của cài đặt.
  /// Người chưa có giọng được gán trước, như lúc mở bài. Null khi bài không còn.
  Future<(Project, Map<int?, TtsVoice>, LessonSettings)?> readSpoken(
    int projectId,
    VoicePack pack,
  ) => _db.transaction(() async {
    await assignMissing(projectId, pack);
    final (project, cast) = await _read(projectId);
    if (project == null) return null;
    final settings = resolveSettings(
      project.settings,
      cast: cast,
      accent: project.accent,
      pack: pack,
    );
    return (project, spokenVoices(cast, pack), settings);
  });

  Future<(Project?, VoiceCast)> _read(int projectId) async {
    final project = await ProjectRepository(_db).findById(projectId);
    return (
      project,
      switch (project?.type) {
        null => const <int?, String?>{},
        ProjectType.passage => {null: project!.voiceId},
        ProjectType.dialogue => {
          for (final character in await CharacterRepository(
            _db,
          ).getByProject(projectId))
            character.id: character.voiceId,
        },
      },
    );
  }

  /// Ghi những giọng đã đổi, và đánh dấu cần tạo lại mọi lượt nghe sẽ khác đi.
  /// So giọng thật sự đọc chứ không so giọng đã gán: đổi giọng một người có thể
  /// làm người khác, đang được quy đổi từ gói khác, đọc bằng giọng khác.
  Future<void> _write(
    int projectId,
    VoiceCast before,
    VoiceCast after,
    VoicePack pack,
  ) async {
    for (final MapEntry(key: characterId, value: voiceId) in after.entries) {
      if (before[characterId] == voiceId) continue;
      if (characterId == null) {
        await (_db.update(_db.projects)..where((p) => p.id.equals(projectId)))
            .write(ProjectsCompanion(voiceId: Value(voiceId)));
      } else {
        await (_db.update(_db.characters)
              ..where((c) => c.id.equals(characterId)))
            .write(CharactersCompanion(voiceId: Value(voiceId)));
      }
    }
    final spokenBefore = spokenVoices(before, pack);
    final spokenAfter = spokenVoices(after, pack);
    for (final MapEntry(key: characterId, value: old) in spokenBefore.entries) {
      if (spokenAfter[characterId] == old) continue;
      await markAudioStale(_db, projectId);
      await (_db.update(_db.segments)..where(
            (s) =>
                s.projectId.equals(projectId) &
                s.characterId.equalsNullable(characterId),
          ))
          .write(const SegmentsCompanion(audioStale: Value(true)));
    }
  }
}
