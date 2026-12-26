import 'package:text_prep/text_prep.dart';

import 'lesson_settings.dart';

final _readable = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Câu có chữ hoặc số để đọc, không chỉ có dấu câu.
bool isReadable(String sentence) => _readable.hasMatch(sentence);

/// Các câu có chữ để đọc của một lượt thoại hoặc một đoạn, đúng thứ tự.
List<String> readableSentences(String text) =>
    splitSentences(text).where(isReadable).toList();

final _whitespace = RegExp(r'\s');

/// Số từ cách nhau bởi khoảng trắng.
int countWords(String text) {
  var count = 0;
  var inWord = false;
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    // Ngoài ASCII mới cần regex: nhanh hơn hẳn với cả thư viện.
    final isSpace = code < 128
        ? code == 32 || (code >= 9 && code <= 13)
        : _whitespace.hasMatch(text[i]);
    if (!isSpace && !inWord) count++;
    inWord = !isSpace;
  }
  return count;
}

/// Độ dài của một lượt thoại hoặc một đoạn. [sentences] chỉ tính câu đọc được.
typedef TextSize = ({int words, int sentences});

TextSize measureText(String text) =>
    (words: countWords(text), sentences: readableSentences(text).length);

const _wordsPerMinute = 150;

/// Thời gian đọc ước tính của một lượt, kể cả nghỉ giữa các câu của nó. [speed]
/// tính bằng phần trăm.
Duration estimateLine(TextSize size, int speed, LessonSettings settings) {
  if (size.sentences == 0) return Duration.zero;
  return Duration(
    milliseconds:
        size.words *
            Duration.millisecondsPerMinute *
            normalSpeed ~/
            (_wordsPerMinute * speed) +
        (size.sentences - 1) * settings.sentencePauseMs,
  );
}

/// Thời lượng ước tính của cả bài, gồm các lượt và tốc độ của người đọc. Khoảng
/// nghỉ được tính như lúc ghép (`TimelineBuilder`).
Duration estimateDuration(
  Iterable<(TextSize size, int speed)> lines,
  LessonSettings settings,
) {
  var total = Duration.zero;
  var turns = 0;
  for (final (size, speed) in lines) {
    if (size.sentences == 0) continue;
    total += estimateLine(size, speed, settings);
    turns++;
  }
  if (turns == 0) return Duration.zero;
  return total +
      Duration(
        milliseconds:
            (turns - 1) * settings.turnPauseMs + 2 * settings.edgePauseMs,
      );
}
