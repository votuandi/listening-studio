import 'package:drift/drift.dart';

import '../../domain/lesson_settings.dart';
import '../database.dart';

/// Cài đặt chung của app. US-36 thêm các mục còn lại.
class AppSettingsRepository {
  AppSettingsRepository(this._db);

  final AppDatabase _db;

  static const _lessonDefaults = 'lesson_defaults';

  /// Nhịp đọc của bài mới.
  Future<LessonSettings> readLessonDefaults() async =>
      _parse(await _find(_lessonDefaults).getSingleOrNull());

  Stream<LessonSettings> watchLessonDefaults() =>
      _find(_lessonDefaults).watchSingleOrNull().map(_parse);

  /// Không đổi các bài đã có.
  Future<void> saveLessonDefaults(LessonSettings settings) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: _lessonDefaults,
          value: settings.toJson(),
        ),
      );

  static LessonSettings _parse(AppSettingRow? row) =>
      LessonSettings.parse(row?.value ?? '{}');

  SimpleSelectStatement<$AppSettingsTable, AppSettingRow> _find(String key) =>
      _db.select(_db.appSettings)..where((s) => s.key.equals(key));
}
