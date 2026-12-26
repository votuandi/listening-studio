import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:text_prep/text_prep.dart'
    show DictionaryDifference, ReadingDictionary, readsDifferently;

import '../../domain/dictionary_check.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../domain/render_script.dart';
import '../../domain/voice_pack.dart';
import '../database.dart';
import 'character_repository.dart';
import 'project_repository.dart';
import 'pronunciation_repository.dart';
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
        final (project, voices, settings) = cast;
        final tuning = LessonTuning(settings, {
          for (final character in await CharacterRepository(
            _db,
          ).getByProject(projectId))
            character.id: character.speedOffset,
        });
        final isPassage = project.type == ProjectType.passage;
        return RenderScript(
          projectId: projectId,
          title: project.title,
          pack: pack,
          settings: settings,
          dictionary: ReadingDictionary(
            await PronunciationRepository(_db).getAll(),
          ),
          lines: [
            for (final segment in await SegmentRepository(
              _db,
            ).getByProject(projectId))
              (
                segmentId: segment.id,
                characterId: segment.characterId,
                text: segment.content,
                voiceId: voices[isPassage ? null : segment.characterId]?.id,
                speed: tuning.speedOf(segment.characterId),
              ),
          ],
        );
      });

  /// Bài vẫn đúng như [script]. False khi bài đã đổi hoặc không còn.
  Future<bool> isCurrent(RenderScript script) async {
    final now = await readScript(script.projectId, script.pack);
    if (now == null) return false;
    final difference = DictionaryDifference(script.dictionary, now.dictionary);
    return now.settings.hasSameLayout(script.settings) &&
        !now.settings.needsAnnouncing(
          script.settings,
          now.settings.announcementsIn(difference),
        ) &&
        listEquals(now.lines, script.lines) &&
        !script.lines.any((line) => difference.affects(line.text)) &&
        !_readsDifferently(script, now.settings);
  }

  /// Có câu nghe khác đi giữa hai cách đọc tag.
  static bool _readsDifferently(RenderScript script, LessonSettings other) =>
      script.lines.any(
        (line) => readsDifferently(line.text, script.settings.tags, other.tags),
      );

  /// Bản đang có chỉ khác [script] ở khoảng nghỉ hoặc cấu trúc bài thi, nên nội
  /// dung bài lấy được từ tệp của nó; riêng câu dẫn có thể phải đọc mới, xem
  /// [LessonSettings.needsAnnouncing]. Null khi có câu của bài phải đọc lại, chưa có bản nào, hoặc không đổi gì: khi
  /// đó bấm tạo lại là để dùng model hay cách đọc mới của app.
  Future<ProjectAudioRow?> findForMix(RenderScript script) =>
      _db.transaction(() async {
        final audio = await find(script.projectId);
        if (audio == null) return null;
        final difference = DictionaryDifference(
          audio.dictionary,
          script.dictionary,
        );
        if (audio.isStale ||
            audio.settings.hasSameLayout(script.settings) &&
                !script.settings.needsAnnouncing(
                  audio.settings,
                  script.settings.announcementsIn(difference),
                ) ||
            audio.modelId != script.pack.modelId ||
            script.lines.any((line) => difference.affects(line.text)) ||
            _readsDifferently(script, audio.settings)) {
          return null;
        }
        final rendered = {
          for (final segment in await SegmentRepository(
            _db,
          ).getByProject(script.projectId))
            segment.id: segment.renderedSpeed,
        };
        final isRead = script.lines.every(
          (line) => rendered[line.segmentId] == line.speed,
        );
        return isRead ? audio : null;
      });

  /// Gói của bản đang có nếu chỉ cần ghép lại, không đọc câu nào. Khi đó làm được
  /// cả khi gói đó đã bị xoá.
  Future<VoicePack?> findPackForMix(int projectId) async {
    final audio = await find(projectId);
    for (final pack in VoicePack.values) {
      if (pack.modelId != audio?.modelId) continue;
      final script = await readScript(projectId, pack);
      if (script == null) continue;
      final old = await findForMix(script);
      if (old == null) continue;
      final difference = DictionaryDifference(
        old.dictionary,
        script.dictionary,
      );
      if (!script.settings.needsAnnouncing(
        old.settings,
        script.settings.announcementsIn(difference),
      )) {
        return pack;
      }
    }
    return null;
  }

  /// Thay bài nghe đang có bằng bản ở [directory], tạo từ [script]. Bài đã bị
  /// sửa trong lúc tạo thì bản mới vẫn được lưu nhưng là bản cũ. [movePosition]
  /// đổi chỗ nghe dở của bản cũ sang bản mới; không có thì nghe từ đầu. Trả về
  /// false và không ghi gì khi bài không còn.
  Future<bool> save(
    RenderScript script, {
    required String directory,
    required Duration duration,
    Duration Function(Duration position)? movePosition,
  }) => _db.transaction(() async {
    final now = await readScript(script.projectId, script.pack);
    if (now == null) return false;
    var position = Duration.zero;
    if (movePosition != null) {
      final old = await find(script.projectId);
      position = movePosition(Duration(milliseconds: old?.positionMs ?? 0));
    }
    final difference = DictionaryDifference(script.dictionary, now.dictionary);
    final stale = [
      for (final line in now.lines)
        if (difference.affects(line.text)) line.segmentId,
    ];
    await _db
        .into(_db.projectAudios)
        .insertOnConflictUpdate(
          ProjectAudiosCompanion.insert(
            projectId: Value(script.projectId),
            directory: directory,
            durationMs: duration.inMilliseconds,
            modelId: script.pack.modelId,
            isStale: Value(
              !listEquals(
                now.lines.map(_content).toList(),
                script.lines.map(_content).toList(),
              ),
            ),
            createdAt: _clock(),
            positionMs: Value(position.inMilliseconds),
            settingsJson: Value(script.settings.toJson()),
            dictionaryJson: Value(
              encodeRules(
                script.dictionary.usedIn([
                  for (final line in script.lines) line.text,
                  ...script.settings.exam.texts.values,
                ]),
              ),
            ),
            staleAnnouncements: Value(
              script.settings
                  .announcementsIn(difference)
                  .map((part) => part.name)
                  .join(','),
            ),
          ),
        );
    // Lượt bị sửa trong lúc tạo thì giữ dấu.
    final rendered = script.lines.map(_content).toSet();
    final fresh = [
      for (final line in now.lines)
        if (rendered.contains(_content(line))) line.segmentId,
    ];
    final bySpeed = <int, List<int>>{};
    for (final line in script.lines) {
      (bySpeed[line.speed] ??= []).add(line.segmentId);
    }
    await _db.batch((batch) {
      batch.update(
        _db.segments,
        const SegmentsCompanion(dictionaryStale: Value(false)),
        where: (s) => s.projectId.equals(script.projectId) & s.dictionaryStale,
      );
      for (final id in stale) {
        batch.update(
          _db.segments,
          const SegmentsCompanion(dictionaryStale: Value(true)),
          where: (s) => s.id.equals(id),
        );
      }
      for (final id in fresh) {
        batch.update(
          _db.segments,
          const SegmentsCompanion(audioStale: Value(false)),
          where: (s) => s.id.equals(id) & s.audioStale,
        );
      }
      for (final MapEntry(key: speed, value: ids) in bySpeed.entries) {
        batch.update(
          _db.segments,
          SegmentsCompanion(renderedSpeed: Value(speed)),
          where: (s) => s.id.isIn(ids),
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

  /// Phần của một lượt mà đổi rồi thì chỉ có tạo lại. Tốc độ không nằm trong
  /// này: nó được so riêng, để đổi về như cũ thì bài lại là mới.
  static Object _content(RenderLine line) =>
      (line.segmentId, line.characterId, line.text, line.voiceId);

  SimpleSelectStatement<$ProjectAudiosTable, ProjectAudioRow> _byProject(
    int projectId,
  ) =>
      _db.select(_db.projectAudios)
        ..where((a) => a.projectId.equals(projectId));
}
