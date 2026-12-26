import 'dart:isolate';

import 'package:text_prep/text_prep.dart';

import 'passage.dart';
import 'reading_time.dart';

/// Lý do bài chưa tạo được âm thanh.
sealed class LessonProblem {
  const LessonProblem();
}

class LessonNothingToRead extends LessonProblem {
  const LessonNothingToRead();
}

class LessonTagProblems extends LessonProblem {
  const LessonTagProblems();
}

/// Câu dẫn có tag sai cú pháp.
class LessonAnnouncementProblems extends LessonProblem {
  const LessonAnnouncementProblems();
}

class LessonTooLong extends LessonProblem {
  const LessonTooLong(this.wordCount);

  final int wordCount;
}

/// Kiểm các lượt thoại hoặc đoạn [lines] và các câu dẫn [announcements] ngay
/// trước khi tạo, cùng thứ tự với
/// nút "Tạo âm thanh". Số liệu trên màn soạn có thể còn chậm hơn chữ vừa gõ. Null
/// khi tạo được.
Future<LessonProblem?> checkLesson(
  List<String> lines, {
  List<String> announcements = const [],
}) async {
  final length = lines.fold(0, (sum, line) => sum + line.length);
  return length <= maxInstantLength
      ? _check(lines, announcements)
      : Isolate.run(() => _check(lines, announcements));
}

LessonProblem? _check(List<String> lines, List<String> announcements) {
  if (!lines.any(isReadable)) return const LessonNothingToRead();
  if (lines.any((line) => countTagProblems(line) > 0)) {
    return const LessonTagProblems();
  }
  if (announcements.any((text) => countTagProblems(text) > 0)) {
    return const LessonAnnouncementProblems();
  }
  final words = lines.fold(0, (sum, line) => sum + countLessonWords(line));
  return words > maxPassageWords ? LessonTooLong(words) : null;
}
