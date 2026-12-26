import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/character.dart';
import '../domain/project.dart';
import '../domain/segment.dart';

// Đổi bảng: tăng `schemaVersion` trong database.dart, chạy các lệnh dưới, rồi
// viết bước migration và test giữ dữ liệu (test/data/app_database/).
//
//   D=test/data/app_database
//   fvm dart run build_runner build
//   fvm dart run drift_dev schema dump lib/data/database.dart $D/schemas/
//   fvm dart run drift_dev schema steps $D/schemas/ lib/data/database.steps.dart
//   fvm dart run drift_dev schema generate --data-classes --companions \
//     $D/schemas/ $D/generated/

@UseRowClass(Project)
class Projects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get type => textEnum<ProjectType>()();
  TextColumn get accent => textEnum<ProjectAccent>()();

  /// Giọng của người đọc, chỉ dùng với đoạn văn.
  TextColumn get voiceId => text().nullable()();
  TextColumn get settingsJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@TableIndex(name: 'characters_by_project', columns: {#projectId, #order})
@UseRowClass(Character)
class Characters extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get projectId =>
      integer().references(Projects, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get voiceId => text().nullable()();
  IntColumn get order => integer()();

  /// Màu của nhân vật, xem `Character.colorIndex`.
  IntColumn get colorIndex => integer()();

  /// Xem `Character.speedOffset`.
  IntColumn get speedOffset => integer().withDefault(const Constant(0))();
}

@TableIndex(name: 'segments_by_project', columns: {#projectId, #order})
@TableIndex(name: 'segments_by_character', columns: {#characterId})
@UseRowClass(Segment)
class Segments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get projectId =>
      integer().references(Projects, #id, onDelete: KeyAction.cascade)();

  /// Không cascade: xoá nhân vật còn lượt thoại sẽ báo lỗi, nơi gọi phải
  /// chuyển hoặc xoá các lượt đó trước (US-17).
  IntColumn get characterId =>
      integer().nullable().references(Characters, #id)();

  // `text` trùng tên hàm dựng cột của Table.
  TextColumn get content => text().named('text')();
  IntColumn get order => integer()();
  IntColumn get paragraphIndex => integer()();

  /// Bật khi chữ, người nói hoặc giọng của đoạn này đổi; tạo lại âm thanh xong
  /// thì tắt. Chỉ có nghĩa khi bài đã có dòng trong [ProjectAudios].
  BoolColumn get audioStale => boolean().withDefault(const Constant(false))();

  /// Tốc độ lúc tạo âm thanh gần nhất, xem `Segment.renderedSpeed`.
  IntColumn get renderedSpeed => integer().nullable()();

  /// Xem `Segment.dictionaryStale`. Được tính lại mỗi khi từ điển phát âm đổi.
  BoolColumn get dictionaryStale =>
      boolean().withDefault(const Constant(false))();
}

/// Lượt thoại đang gõ dở ở thanh soạn, mỗi bài tối đa một dòng. Để riêng nên
/// không bị tính là lượt thoại của bài.
@DataClassName('TurnDraftRow')
class TurnDrafts extends Table {
  IntColumn get projectId =>
      integer().references(Projects, #id, onDelete: KeyAction.cascade)();

  /// Người nói giáo viên tự chọn.
  IntColumn get characterId => integer().nullable().references(
    Characters,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get content => text().named('text')();

  @override
  Set<Column<Object>> get primaryKey => {projectId};
}

/// Danh sách chữ, lưu dạng mảng JSON.
class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List<Object?>).cast<String>();

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

@DataClassName('AudioCacheEntry')
class AudioCache extends Table {
  TextColumn get hash => text()();
  TextColumn get filePath => text()();
  IntColumn get durationMs => integer()();
  TextColumn get modelId => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// Từ lạ trong câu, dạng mảng JSON, xem `PcmAudio.unknownWords`.
  TextColumn get unknownWords => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();

  @override
  Set<Column<Object>> get primaryKey => {hash};
}

/// Bài nghe đã tạo, mỗi bài tối đa một bản. Có dòng nghĩa là thư mục
/// [directory] đã ghi xong trọn vẹn.
@DataClassName('ProjectAudioRow')
class ProjectAudios extends Table {
  IntColumn get projectId =>
      integer().references(Projects, #id, onDelete: KeyAction.cascade)();

  /// Tên thư mục chứa WAV và `timeline.json`, xem `ProjectAudioStore`.
  TextColumn get directory => text()();
  IntColumn get durationMs => integer()();

  /// Model đã đọc bài này.
  TextColumn get modelId => text()();

  /// Bài đã đổi sau khi tạo.
  BoolColumn get isStale => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  /// Chỗ đang nghe dở, 0 khi chưa nghe hoặc đã nghe hết.
  IntColumn get positionMs => integer().withDefault(const Constant(0))();

  /// Tuỳ chỉnh lúc tạo, cùng dạng với `projects.settings_json`.
  TextColumn get settingsJson => text().withDefault(const Constant('{}'))();

  /// Các mục của từ điển phát âm mà bản này đã dùng, xem `encodeRules`.
  TextColumn get dictionaryJson => text().withDefault(const Constant('[]'))();

  /// Tên các câu dẫn nghe khác đi vì từ điển phát âm đã đổi, cách nhau dấu phẩy.
  /// Được tính lại mỗi khi từ điển đổi, nên đổi về như cũ thì lại rỗng.
  TextColumn get staleAnnouncements => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {projectId};
}

enum ExportFormat { mp3, m4a, wav }

@TableIndex(name: 'exports_by_project', columns: {#projectId})
@DataClassName('ExportRecord')
class Exports extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get projectId =>
      integer().references(Projects, #id, onDelete: KeyAction.cascade)();
  TextColumn get format => textEnum<ExportFormat>()();
  TextColumn get filePath => text()();

  /// Số byte của tệp.
  IntColumn get size => integer()();
  DateTimeColumn get createdAt => dateTime()();
}

/// Giọng được đánh dấu ★; có dòng là yêu thích.
class FavoriteVoices extends Table {
  TextColumn get voiceId => text()();

  @override
  Set<Column<Object>> get primaryKey => {voiceId};
}

/// Cài đặt chung của app, mỗi mục một dòng, xem `AppSettingsRepository`.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Từ điển phát âm dùng chung cho mọi bài.
class Pronunciations extends Table {
  TextColumn get word => text()();
  TextColumn get replacement => text()();

  /// Chỉ khớp khi đúng cả chữ hoa, chữ thường.
  BoolColumn get matchCase => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {word};
}
