import 'package:drift/drift.dart';

import '../../domain/project.dart';
import '../../domain/render_script.dart';
import '../../domain/voice_pack.dart';
import '../database.dart';
import 'project_repository.dart';
import 'segment_repository.dart';
import 'voice_repository.dart';

/// Bài nghe đã tạo của từng bài. Chỉ quản lý bản ghi, không đụng tệp.
class ProjectAudioRepository {
  ProjectAudioRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  Future<ProjectAudioRow?> find(int projectId) =>
      _byProject(projectId).getSingleOrNull();

  Stream<ProjectAudioRow?> watch(int projectId) =>
      _byProject(projectId).watchSingleOrNull();

  /// Bài còn trong máy, dù đã có âm thanh hay chưa.
  Future<bool> exists(int projectId) async =>
      await ProjectRepository(_db).findById(projectId) != null;

  /// Tên mọi thư mục đang được dùng.
  Future<Set<String>> directories() async => {
    for (final row in await _db.select(_db.projectAudios).get()) row.directory,
  };

  /// Những gì sẽ được đọc nếu tạo bài ngay bây giờ bằng [pack]. Null khi bài
  /// không còn.
  Future<RenderScript?> readScript(int projectId, VoicePack pack) =>
      _db.transaction(() async {
        final cast = await VoiceRepository(_db).readSpoken(projectId, pack);
        if (cast == null) return null;
        final (project, voices) = cast;
        final isPassage = project.type == ProjectType.passage;
        return RenderScript(
          projectId: projectId,
          title: project.title,
          pack: pack,
          lines: [
            for (final segment in await SegmentRepository(
              _db,
            ).getByProject(projectId))
              (
                segmentId: segment.id,
                characterId: segment.characterId,
                text: segment.content,
                voiceId: voices[isPassage ? null : segment.characterId]?.id,
              ),
          ],
        );
      });

  /// Bài vẫn đúng như [script]. False khi bài đã đổi hoặc không còn.
  Future<bool> isCurrent(RenderScript script) async {
    final now = await readScript(script.projectId, script.pack);
    return now != null && _isSame(now.lines, script.lines);
  }

  /// Thay bài nghe đang có bằng bản ở [directory], tạo từ [script]. Bài đã bị
  /// sửa trong lúc tạo thì bản mới vẫn được lưu nhưng là bản cũ. Trả về false
  /// và không ghi gì khi bài không còn.
  Future<bool> save(
    RenderScript script, {
    required String directory,
    required Duration duration,
  }) => _db.transaction(() async {
    final now = await readScript(script.projectId, script.pack);
    if (now == null) return false;
    await _db
        .into(_db.projectAudios)
        .insertOnConflictUpdate(
          ProjectAudiosCompanion.insert(
            projectId: Value(script.projectId),
            directory: directory,
            durationMs: duration.inMilliseconds,
            modelId: script.pack.modelId,
            isStale: Value(!_isSame(now.lines, script.lines)),
            createdAt: _clock(),
            // Chỗ nghe dở của bản cũ không còn đúng với bản mới.
            positionMs: const Value(0),
          ),
        );
    // Lượt bị sửa trong lúc tạo thì giữ dấu.
    final rendered = script.lines.toSet();
    final fresh = [
      for (final line in now.lines)
        if (rendered.contains(line)) line.segmentId,
    ];
    await _db.batch((batch) {
      for (final id in fresh) {
        batch.update(
          _db.segments,
          const SegmentsCompanion(audioStale: Value(false)),
          where: (s) => s.id.equals(id) & s.audioStale,
        );
      }
    });
    return true;
  });

  /// Nhớ chỗ đang nghe của bản ở [directory]. Bài vừa được tạo lại hoặc đã bị
  /// xoá thì không ghi gì.
  Future<void> savePosition(
    int projectId, {
    required String directory,
    required Duration position,
  }) =>
      (_db.update(_db.projectAudios)..where(
            (a) =>
                a.projectId.equals(projectId) & a.directory.equals(directory),
          ))
          .write(
            ProjectAudiosCompanion(positionMs: Value(position.inMilliseconds)),
          );

  static bool _isSame(List<RenderLine> a, List<RenderLine> b) =>
      a.length == b.length && a.indexed.every((line) => b[line.$1] == line.$2);

  SimpleSelectStatement<$ProjectAudiosTable, ProjectAudioRow> _byProject(
    int projectId,
  ) =>
      _db.select(_db.projectAudios)
        ..where((a) => a.projectId.equals(projectId));
}
