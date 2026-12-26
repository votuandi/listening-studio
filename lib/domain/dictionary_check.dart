import 'dart:convert';

import 'package:text_prep/text_prep.dart';

import 'exam_settings.dart';
import 'lesson_settings.dart';

/// Từ gốc và cách đọc dài nhất.
const maxDictionaryText = 100;

/// Số mục nhiều nhất, để bản export luôn import lại được.
const maxDictionaryEntries = 5000;

/// Từ gốc hoặc cách đọc lưu được, sau khi đã gọn lại.
bool isUsableText(String text) =>
    isDictionaryText(text) && text.length <= maxDictionaryText;

/// Dạng lưu của các mục mà một bài nghe đã dùng.
String encodeRules(ReadingDictionary dictionary) => jsonEncode([
  for (final rule in dictionary.rules)
    [rule.word, rule.reading, rule.matchCase],
]);

ReadingDictionary decodeRules(String json) => json == '[]'
    ? ReadingDictionary.empty
    : ReadingDictionary([
        for (final rule in jsonDecode(json) as List<Object?>)
          if (rule case [
            final String word,
            final String reading,
            final bool matchCase,
          ])
            (word: word, reading: reading, matchCase: matchCase),
      ]);

/// Một bài đã có âm thanh. Các cài đặt và từ điển (dạng [encodeRules]) để
/// nguyên JSON: chúng được đọc ở isolate nền.
typedef LessonReadings = ({
  int projectId,

  /// Cài đặt của bài hiện tại, và số nhân vật để ra câu dẫn mẫu.
  String settings,
  int characterCount,
  List<({int id, String text, bool isStale})> segments,

  /// Lúc tạo.
  String renderedSettings,
  String renderedDictionary,

  /// Xem `ProjectAudios.staleAnnouncements`.
  String staleAnnouncements,
});

/// Việc phải ghi sau khi từ điển đổi. [sentences] là số câu nghe khác đi vì lần
/// đổi này và phải tạo lại.
typedef DictionaryCheck = ({
  int sentences,
  List<int> staleSegments,
  List<int> freshSegments,
  Map<int, String> announcements,
});

/// So [lessons] với từ điển vừa đổi từ [before] sang [after]. Dấu "cần tạo lại"
/// và số câu cùng dựa vào [DictionaryDifference.affects]. Chỉ những chữ mà lần
/// đổi này đụng tới mới được xét lại.
DictionaryCheck checkLessons(
  List<LessonReadings> lessons,
  ReadingDictionary before,
  ReadingDictionary after,
) {
  final edit = DictionaryDifference(before, after);
  var sentences = 0;
  final stale = <int>[];
  final fresh = <int>[];
  final announcements = <int, String>{};
  for (final lesson in lessons) {
    late final sinceRender = DictionaryDifference(
      decodeRules(lesson.renderedDictionary),
      after,
    );
    void count(String text) {
      if (!edit.affects(text)) return;
      sentences += splitSentences(text)
          .where((s) => edit.affects(s) && sinceRender.affects(s))
          .length;
    }

    /// [text] đã được đọc lúc tạo; [isStale] là dấu của nó trước lần đổi này.
    bool check(String text, {required bool isStale}) =>
        edit.affects(text) ? sinceRender.affects(text) : isStale;

    for (final segment in lesson.segments) {
      count(segment.text);
      final isStale = check(segment.text, isStale: segment.isStale);
      if (isStale != segment.isStale) (isStale ? stale : fresh).add(segment.id);
    }
    // Chỉ câu dẫn đang bật mới phải tạo lại, còn dấu thì theo câu dẫn của bản đã
    // tạo, để bật lại là biết ngay.
    LessonSettings.parse(lesson.settings).exam
        .announcements(lesson.characterCount)
        .values
        .forEach(count);
    final rendered = LessonSettings.parse(lesson.renderedSettings).exam.texts;
    final old = lesson.staleAnnouncements.split(',');
    final now = [
      for (final part in announcedParts)
        if (check(rendered[part] ?? '', isStale: old.contains(part.name)))
          part.name,
    ].join(',');
    if (now != lesson.staleAnnouncements) {
      announcements[lesson.projectId] = now;
    }
  }
  return (
    sentences: sentences,
    staleSegments: stale,
    freshSegments: fresh,
    announcements: announcements,
  );
}
