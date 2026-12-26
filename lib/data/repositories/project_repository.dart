import 'dart:convert';

import 'package:audio_mix/audio_mix.dart' show LessonPart;
import 'package:drift/drift.dart';
import 'package:drift/extensions/json1.dart';
import 'package:text_prep/text_prep.dart'
    show ReadingDictionary, TagOptions, readsDifferently;

import '../../core/tts/voice_assignment.dart';
import '../../domain/character.dart';
import '../../domain/dictionary_check.dart';
import '../../domain/exam_settings.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../../domain/reading_time.dart';
import '../../domain/voice_pack.dart';
import '../database.dart';
import 'app_settings_repository.dart';
import 'character_repository.dart';

class ProjectRepository {
  ProjectRepository(this._db, {this._clock = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Độ dài của từng lượt theo id, để [watchAll] không tách câu lại cả thư viện
  /// sau mỗi thay đổi.
  final _sizes = <int, (String, TagOptions, TextSize)>{};

  /// Mọi đường tạo bài đều qua đây. Không có [settingsJson] thì bài lấy nhịp đọc
  /// giáo viên đã đặt làm mặc định.
  Future<Project> create({
    required String title,
    required ProjectType type,
    required ProjectAccent accent,
    String? settingsJson,
  }) => _db.transaction(() async {
    final now = _clock();
    final defaults = AppSettingsRepository(_db);
    return _db
        .into(_db.projects)
        .insertReturning(
          ProjectsCompanion.insert(
            title: title,
            type: type,
            accent: accent,
            settingsJson: Value(
              settingsJson ?? (await defaults.readLessonDefaults()).toJson(),
            ),
            createdAt: now,
            updatedAt: now,
          ),
        );
  });

  /// Tạo bài với số thứ tự nhỏ nhất mà tiêu đề [titleFor] chưa bài nào dùng.
  /// Hội thoại có sẵn hai nhân vật A và B.
  Future<Project> createNumbered({
    required String Function(int number) titleFor,
    required ProjectType type,
    required ProjectAccent accent,
  }) => _db.transaction(() async {
    final title = _db.projects.title;
    final titles = await (_db.selectOnly(
      _db.projects,
    )..addColumns([title])).map((row) => row.read(title)!).get();
    final used = titles.toSet();
    var number = 1;
    while (used.contains(titleFor(number))) {
      number++;
    }
    final project = await create(
      title: titleFor(number),
      type: type,
      accent: accent,
    );
    if (type == ProjectType.dialogue) {
      final characters = CharacterRepository(_db, clock: _clock);
      for (var i = 0; i < minCharacters; i++) {
        await characters.create(projectId: project.id);
      }
    }
    return project;
  });

  Future<Project?> findById(int id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).getSingleOrNull();

  /// Mới sửa nằm trước. Thời gian lưu tới giây nên bài cùng giây xếp theo id.
  /// [activeModelId] là model đang dùng để đọc: bài tạo bằng model khác thì cần
  /// tạo lại. Null khi máy không có gói nào, lúc đó bài đã tạo vẫn dùng được.
  Stream<List<ProjectSummary>> watchAll({String? activeModelId}) {
    final projects = _db.projects;
    final segments = _db.segments;
    final characters = _db.characters;
    // Gom các lượt và nhân vật của mỗi bài thành một ô, để mỗi bài là một dòng.
    final lines = subqueryExpression<String>(
      _db.selectOnly(segments)
        ..addColumns([
          jsonGroupArray(
            _jsonArray([
              segments.id,
              segments.characterId,
              segments.renderedSpeed,
              segments.content,
              segments.dictionaryStale,
            ]),
          ),
        ])
        ..where(segments.projectId.equalsExp(projects.id)),
    );
    final cast = subqueryExpression<String>(
      _db.selectOnly(characters)
        ..addColumns([
          jsonGroupArray(
            _jsonArray([
              characters.id,
              characters.speedOffset,
              characters.voiceId,
            ]),
          ),
        ])
        ..where(characters.projectId.equalsExp(projects.id)),
    );
    final audios = _db.projectAudios;
    final query =
        _db.select(projects).join([
            leftOuterJoin(audios, audios.projectId.equalsExp(projects.id)),
          ])
          ..addColumns([lines, cast])
          ..orderBy([
            OrderingTerm.desc(projects.updatedAt),
            OrderingTerm.desc(projects.id),
          ]);
    final live = <int>{};
    return query
        .map(
          (row) => _summarize(
            row.readTable(projects),
            live: live,
            lines: row.read(lines)!,
            cast: row.read(cast)!,
            audio: row.readTableOrNull(audios),
            activeModelId: activeModelId,
          ),
        )
        .watch()
        .map((projects) {
          // Lượt đã xoá thì thôi nhớ số đo của nó.
          _sizes.removeWhere((id, _) => !live.contains(id));
          live.clear();
          return projects;
        });
  }

  static Expression<String> _jsonArray(List<Expression> values) =>
      FunctionCallExpression('json_array', values);

  ProjectSummary _summarize(
    Project project, {
    required Set<int> live,
    required String lines,
    required String cast,
    required ProjectAudioRow? audio,
    required String? activeModelId,
  }) {
    final settings = project.settings;
    final offsets = <int, int>{};
    final voices = <int?, String?>{
      if (project.type == ProjectType.passage) null: project.voiceId,
    };
    for (final row in jsonDecode(cast) as List<Object?>) {
      if (row case [final int id, final int offset, final String? voiceId]) {
        offsets[id] = offset;
        voices[id] = voiceId;
      }
    }
    final sizes = <(TextSize, int)>[];
    var wordCount = 0;
    final rendered = audio?.settings;
    var readingChanged = false;
    for (final row in jsonDecode(lines) as List<Object?>) {
      final [id!, characterId, renderedSpeed, text!, dictionaryStale] =
          row! as List<Object?>;
      live.add(id as int);
      final speed = settings.speedOf(offsets[characterId] ?? 0);
      final size = _sizeOf(id, text as String, settings.tags);
      wordCount += size.words;
      sizes.add((size, speed));
      readingChanged |=
          dictionaryStale == 1 ||
          renderedSpeed != null && renderedSpeed != speed ||
          rendered != null &&
              readsDifferently(text, rendered.tags, settings.tags);
    }
    final resolved = audio == null
        ? settings
        : resolveSettings(
            settings,
            cast: voices,
            accent: project.accent,
            pack: audio.pack,
          );
    return ProjectSummary(
      project: project,
      characterCount: offsets.length,
      wordCount: wordCount,
      estimatedDuration: estimateDuration(
        sizes,
        settings,
        characterCount: characterCountOf(voices),
      ),
      audioStatus: audio == null
          ? AudioStatus.notCreated
          : audioStatusOf(
              isStale: audio.isStale,
              modelId: audio.modelId,
              activeModelId: activeModelId,
              readingChanged:
                  readingChanged ||
                  resolved.needsAnnouncing(rendered!, audio.reread),
              layoutChanged: !resolved.hasSameLayout(rendered!),
            ),
    );
  }

  TextSize _sizeOf(int segmentId, String text, TagOptions tags) {
    if (_sizes[segmentId] case (final known, final knownTags, final size)
        when known == text && knownTags == tags) {
      return size;
    }
    final size = measureText(text, tags: tags);
    _sizes[segmentId] = (text, tags, size);
    return size;
  }

  /// Theo dõi một bài; null khi bài không còn.
  Stream<Project?> watchById(int id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).watchSingleOrNull();

  /// Chỉ đổi tiêu đề, để ô tiêu đề không ghi đè vùng giọng vừa đổi. Trả về
  /// false khi bài không còn.
  Future<bool> rename(int id, String title) async {
    final rows = await (_db.update(_db.projects)..where((p) => p.id.equals(id)))
        .write(
          ProjectsCompanion(title: Value(title), updatedAt: Value(_clock())),
        );
    return rows > 0;
  }

  /// Lưu tiêu đề, accent, tuỳ chỉnh và đặt lại thời gian sửa. Trả về false khi
  /// bài không còn.
  Future<bool> update(Project project) async {
    final rows =
        await (_db.update(
          _db.projects,
        )..where((p) => p.id.equals(project.id))).write(
          ProjectsCompanion(
            title: Value(project.title),
            accent: Value(project.accent),
            settingsJson: Value(project.settingsJson),
            updatedAt: Value(_clock()),
          ),
        );
    return rows > 0;
  }

  /// Lưu nhịp đọc của bài và tốc độ riêng của các nhân vật. Trạng thái âm thanh
  /// được suy ra khi đọc, nên không phải đánh dấu gì. Trả về false khi bài không
  /// còn.
  Future<bool> saveTuning(int id, LessonTuning tuning) => _db.transaction(
    () async {
      final rows =
          await (_db.update(_db.projects)..where((p) => p.id.equals(id))).write(
            ProjectsCompanion(
              settingsJson: Value(tuning.settings.toJson()),
              updatedAt: Value(_clock()),
            ),
          );
      for (final MapEntry(:key, :value) in tuning.speedOffsets.entries) {
        await (_db.update(_db.characters)
              ..where((c) => c.id.equals(key) & c.projectId.equals(id)))
            .write(CharactersCompanion(speedOffset: Value(value)));
      }
      return rows > 0;
    },
  );

  /// Xoá bài cùng nhân vật, lượt thoại và lịch sử xuất. Không xoá tệp âm thanh.
  Future<void> delete(int id) =>
      (_db.delete(_db.projects)..where((p) => p.id.equals(id))).go();
}

extension ProjectAudioSettings on ProjectAudioRow {
  /// Bản chốt của cài đặt lúc tạo, xem [LessonSettings.resolve].
  LessonSettings get settings => LessonSettings.parse(settingsJson);

  /// Các mục của từ điển phát âm mà bản này đã dùng.
  ReadingDictionary get dictionary => decodeRules(dictionaryJson);

  /// Các câu dẫn nghe khác đi vì từ điển phát âm đã đổi.
  Set<LessonPart> get reread {
    final names = staleAnnouncements.split(',');
    return {
      for (final part in announcedParts)
        if (names.contains(part.name)) part,
    };
  }

  /// Gói đã đọc bài này.
  VoicePack get pack => VoicePack.values.firstWhere(
    (pack) => pack.modelId == modelId,
    orElse: () => VoicePack.standard,
  );
}

/// Bài nghe đã tạo không còn khớp với bài, và không cách nào ngoài tạo lại. Tốc
/// độ và khoảng nghỉ thì không cần: chúng được so với lần tạo gần nhất. Gọi trong cùng transaction với mọi
/// thay đổi làm khác điều sẽ nghe: chữ, thứ tự, người nói, giọng đọc.
Future<void> markAudioStale(AppDatabase db, int projectId) =>
    (db.update(db.projectAudios)..where((a) => a.projectId.equals(projectId)))
        .write(const ProjectAudiosCompanion(isStale: Value(true)));

/// Đặt lại thời gian sửa của bài khi nhân vật hoặc lượt thoại của nó đổi. Trả
/// về false khi bài không còn.
Future<bool> touchProject(AppDatabase db, int projectId, DateTime now) async {
  final rows =
      await (db.update(db.projects)..where((p) => p.id.equals(projectId)))
          .write(ProjectsCompanion(updatedAt: Value(now)));
  return rows > 0;
}
