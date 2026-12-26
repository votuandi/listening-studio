import 'dart:convert';

import 'package:text_prep/text_prep.dart';

/// Từ gốc và cách đọc dài nhất.
const maxDictionaryText = 100;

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

/// Một bài đã có âm thanh: chữ của các lượt, các câu dẫn theo tên, và từ điển
/// (dạng [encodeRules]) lúc tạo.
typedef LessonReadings = ({
  int projectId,
  String rendered,
  List<({int id, String text, bool isStale})> segments,
  Map<String, String> announcements,
  List<String> staleAnnouncements,
});

/// Việc phải ghi sau khi từ điển đổi. [sentences] là số câu nghe khác đi vì lần
/// đổi này và phải tạo lại.
typedef DictionaryCheck = ({
  int sentences,
  List<int> staleSegments,
  List<int> freshSegments,
  Map<int, List<String>> announcements,
});

/// So [lessons] với từ điển vừa đổi từ [before] sang [after]. Chỉ những chữ mà
/// lần đổi này đụng tới mới được xét lại.
DictionaryCheck checkLessons(
  List<LessonReadings> lessons,
  ReadingDictionary before,
  ReadingDictionary after,
) {
  final edit = DictionaryDifference(before, after);
  var sentences = 0;
  final stale = <int>[];
  final fresh = <int>[];
  final announcements = <int, List<String>>{};
  for (final lesson in lessons) {
    late final sinceRender = DictionaryDifference(
      decodeRules(lesson.rendered),
      after,
    );

    /// Null khi lần đổi này không đụng tới [text].
    bool? check(String text) {
      if (!edit.affects(text)) return null;
      sentences += splitSentences(text)
          .where((s) => edit.affects(s) && sinceRender.affects(s))
          .length;
      return sinceRender.affects(text);
    }

    for (final segment in lesson.segments) {
      final isStale = check(segment.text);
      if (isStale == null || isStale == segment.isStale) continue;
      (isStale ? stale : fresh).add(segment.id);
    }
    final old = lesson.staleAnnouncements.toSet();
    final now = {
      for (final MapEntry(key: part, value: text)
          in lesson.announcements.entries)
        if (check(text) ?? old.contains(part)) part,
    };
    if (now.length != old.length || !now.containsAll(old)) {
      announcements[lesson.projectId] = [...now];
    }
  }
  return (
    sentences: sentences,
    staleSegments: stale,
    freshSegments: fresh,
    announcements: announcements,
  );
}
