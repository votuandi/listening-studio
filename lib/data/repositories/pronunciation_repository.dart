import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:text_prep/text_prep.dart' hide Pronunciation;

import '../../domain/dictionary_check.dart';
import '../../domain/reading_time.dart' show maxInstantLength;
import '../database.dart';
import 'project_repository.dart';

/// Từ gốc đã có trong từ điển, là mục [existing].
class DuplicateWordException implements Exception {
  const DuplicateWordException(this.existing);

  final ReadingRule existing;
}

/// Từ điển phát âm dùng chung cho mọi bài. Mỗi thay đổi cũng đánh dấu lại các
/// câu nghe khác đi ở mọi bài đã có âm thanh, trong cùng transaction, và trả về
/// số câu cần tạo lại vì thay đổi đó.
class PronunciationRepository {
  PronunciationRepository(this._db);

  final AppDatabase _db;

  Stream<List<ReadingRule>> watchAll() =>
      _db.select(_db.pronunciations).watch().map(_toRules);

  Future<List<ReadingRule>> getAll() async =>
      _toRules(await _db.select(_db.pronunciations).get());

  /// Ghi một mục. [replacing] là từ gốc của mục đang sửa. Ném
  /// [DuplicateWordException] khi một mục khác đã có từ này.
  Future<int> save(ReadingRule rule, {String? replacing}) {
    final tidy = _tidy(rule);
    return _change((rules) async {
      for (final other in rules) {
        if (other.word != replacing && sameWord(other, tidy)) {
          throw DuplicateWordException(other);
        }
      }
      if (replacing != null) await _remove([replacing]);
      await _add([tidy]);
    });
  }

  Future<int> delete(String word) => _change((_) => _remove([word]));

  /// Đưa [incoming] vào từ điển. Mục trùng với mục đang có thì thay khi
  /// [overwrite], còn không thì bỏ qua. Hỏng giữa chừng thì từ điển không đổi.
  Future<int> import(
    Iterable<ReadingRule> incoming, {
    required bool overwrite,
  }) => _change((rules) async {
    final byKey = <String, List<ReadingRule>>{};
    for (final rule in rules) {
      (byKey[dictionaryKey(rule.word)] ??= []).add(rule);
    }
    final added = <ReadingRule>[];
    final removed = <String>[];
    for (final rule in incoming.map(_tidy)) {
      final same = [
        ...?byKey[dictionaryKey(rule.word)]?.where(
          (other) => sameWord(other, rule),
        ),
      ];
      if (same.isNotEmpty && !overwrite) continue;
      removed.addAll([for (final other in same) other.word]);
      added.add(rule);
    }
    await _remove(removed);
    await _add(added);
  });

  static ReadingRule _tidy(ReadingRule rule) => (
    word: tidyDictionaryText(rule.word),
    reading: tidyDictionaryText(rule.reading),
    matchCase: rule.matchCase,
  );

  static List<ReadingRule> _toRules(List<Pronunciation> rows) => [
    for (final row in rows)
      (word: row.word, reading: row.replacement, matchCase: row.matchCase),
  ];

  Future<void> _remove(List<String> words) => _db.batch((batch) {
    for (final word in words) {
      batch.deleteWhere(_db.pronunciations, (p) => p.word.equals(word));
    }
  });

  Future<void> _add(List<ReadingRule> rules) => _db.batch(
    (batch) => batch.insertAllOnConflictUpdate(_db.pronunciations, [
      for (final rule in rules)
        PronunciationsCompanion.insert(
          word: rule.word,
          replacement: rule.reading,
          matchCase: Value(rule.matchCase),
        ),
    ]),
  );

  Future<int> _change(Future<void> Function(List<ReadingRule> rules) write) =>
      _db.transaction(() async {
        final before = await getAll();
        await write(before);
        final after = await getAll();
        final lessons = await _lessons();
        final length = lessons.fold(
          0,
          (sum, lesson) =>
              lesson.segments.fold(sum, (sum, s) => sum + s.text.length),
        );
        // Có thể là chữ của mọi bài trong máy, nên so ở isolate khác.
        final check = length <= maxInstantLength
            ? _check(lessons, before, after)
            : await _checkInBackground(lessons, before, after);
        await _db.batch((batch) {
          for (final (ids, isStale) in [
            (check.staleSegments, true),
            (check.freshSegments, false),
          ]) {
            for (final id in ids) {
              batch.update(
                _db.segments,
                SegmentsCompanion(dictionaryStale: Value(isStale)),
                where: (s) => s.id.equals(id),
              );
            }
          }
          for (final MapEntry(key: id, value: parts)
              in check.announcements.entries) {
            batch.update(
              _db.projectAudios,
              ProjectAudiosCompanion(
                staleAnnouncements: Value(parts.join(',')),
              ),
              where: (a) => a.projectId.equals(id),
            );
          }
        });
        return check.sentences;
      });

  /// Mọi bài đã có âm thanh.
  Future<List<LessonReadings>> _lessons() async {
    final audios = await _db.select(_db.projectAudios).get();
    if (audios.isEmpty) return const [];
    final segments = <int, List<({int id, String text, bool isStale})>>{};
    final rows =
        await (_db.select(_db.segments)..where(
              (s) => s.projectId.isInQuery(
                _db.selectOnly(_db.projectAudios)
                  ..addColumns([_db.projectAudios.projectId]),
              ),
            ))
            .get();
    for (final row in rows) {
      (segments[row.projectId] ??= []).add((
        id: row.id,
        text: row.content,
        isStale: row.dictionaryStale,
      ));
    }
    return [
      for (final audio in audios)
        (
          projectId: audio.projectId,
          rendered: audio.dictionaryJson,
          segments: segments[audio.projectId] ?? const [],
          announcements: {
            for (final MapEntry(key: part, value: text)
                in audio.settings.exam.texts.entries)
              part.name: text,
          },
          staleAnnouncements: [for (final part in audio.reread) part.name],
        ),
    ];
  }
}

DictionaryCheck _check(
  List<LessonReadings> lessons,
  List<ReadingRule> before,
  List<ReadingRule> after,
) => checkLessons(lessons, ReadingDictionary(before), ReadingDictionary(after));

Future<DictionaryCheck> _checkInBackground(
  List<LessonReadings> lessons,
  List<ReadingRule> before,
  List<ReadingRule> after,
) => Isolate.run(() => _check(lessons, before, after));
