import 'dart:isolate';

import 'package:audio_mix/audio_mix.dart' show LessonPart, beepLength;
import 'package:text_prep/text_prep.dart';

import 'lesson_settings.dart';

/// Số ký tự tối đa để tách câu và đo ngay mà không làm chậm khung hình. Dài hơn
/// thì làm ở isolate khác.
const maxInstantLength = 2000;

/// Các câu có chữ để đọc của một lượt thoại hoặc một đoạn, đúng thứ tự, còn
/// nguyên tag.
Iterable<String> readableSentences(String text) =>
    splitSentences(text).where(isReadable);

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

/// Số từ giáo viên thấy trong transcript, không tính cú pháp tag.
int countLessonWords(String text) => countWords(transcriptText(text));

/// Độ dài của một lượt thoại hoặc một đoạn. [sentences] chỉ tính câu đọc được.
class TextSize {
  const TextSize({
    this.words = 0,
    this.sentences = 0,
    this.spokenWords = 0,
    this.sentenceGaps = 0,
    this.tagPauseMs = 0,
    this.pauseBeforeMs = 0,
    this.pauseAfterMs = 0,
  });

  /// Số từ hiện ra.
  final int words;
  final int sentences;

  /// Số tiếng phải đọc: mỗi chữ cái đánh vần và mỗi chữ số là một tiếng.
  final int spokenWords;

  /// Số chỗ giữa hai câu dùng khoảng nghỉ của bài, không có `[pause N]`.
  final int sentenceGaps;

  /// `[pause N]` và nhịp đánh vần ở trong lượt.
  final int tagPauseMs;

  /// `[pause N]` ở đầu và cuối lượt. Lượt không có gì để đọc thì dồn cả vào
  /// [pauseBeforeMs].
  final int pauseBeforeMs;
  final int pauseAfterMs;
}

/// Đo một lượt thoại hoặc một đoạn khi tag được đọc theo [tags].
TextSize measureText(String text, {TagOptions tags = const TagOptions()}) {
  final words = countLessonWords(text);
  final sentences = [
    for (final sentence in splitSentences(text))
      outlineSentence(sentence, options: tags),
  ];
  var count = 0;
  var gaps = 0;
  var inner = Duration.zero;
  var before = Duration.zero;
  var pending = Duration.zero;
  for (final ScriptSentence(:parts, :pauseAfter) in sentences) {
    if (parts.isNotEmpty) {
      pending += parts.first.before;
      if (count == 0) {
        before = pending;
      } else if (pending > Duration.zero) {
        inner += pending;
      } else {
        gaps++;
      }
      pending = Duration.zero;
      for (final part in parts.skip(1)) {
        inner += part.before;
      }
      count++;
    }
    pending += pauseAfter;
  }
  return TextSize(
    words: words,
    sentences: count,
    spokenWords: words + _extraWords(text, tags),
    sentenceGaps: gaps,
    tagPauseMs: inner.inMilliseconds,
    pauseBeforeMs: (count == 0 ? pending : before).inMilliseconds,
    pauseAfterMs: count == 0 ? 0 : pending.inMilliseconds,
  );
}

/// Số tiếng của các tag nhiều hơn số từ chúng hiện ra.
int _extraWords(String text, TagOptions options) {
  var extra = 0;
  for (final tag in parseTags(text)) {
    if (tag.problem != null || tag.kind == TagKind.pause) continue;
    final spoken = switch (tag.kind) {
      TagKind.spell =>
        tag.spelling(options, Accent.us).map((unit) => unit.text),
      TagKind.digits => [tag.digitWords(options)],
      TagKind.say || TagKind.pause => [tag.spoken],
    };
    extra += countWords(spoken.join(' ')) - countWords(tag.display);
  }
  return extra;
}

/// Như [measureText], ngoài main isolate.
Future<TextSize> measureLater(String text, TagOptions tags) =>
    Isolate.run(() => measureText(text, tags: tags));

const _wordsPerMinute = 150;

/// Thời gian đọc ước tính của một lượt, kể cả nghỉ giữa các câu của nó và các
/// `[pause N]`. [speed] tính bằng phần trăm.
Duration estimateLine(TextSize size, int speed, LessonSettings settings) =>
    _reading(size, speed, settings) +
    Duration(milliseconds: size.pauseBeforeMs + size.pauseAfterMs);

Duration _reading(TextSize size, int speed, LessonSettings settings) =>
    size.sentences == 0
    ? Duration.zero
    : Duration(
        milliseconds:
            size.spokenWords *
                Duration.millisecondsPerMinute *
                normalSpeed ~/
                (_wordsPerMinute * speed) +
            size.sentenceGaps * settings.sentencePauseMs +
            size.tagPauseMs,
      );

/// Thời lượng ước tính của cả bài, gồm các lượt và tốc độ của người đọc, kèm cấu
/// trúc bài thi. Khoảng nghỉ được tính như lúc ghép (`TimelineBuilder`). Bài
/// chưa có gì để đọc thì là 0. [characterCount] là số nhân vật của hội thoại, 0
/// với đoạn văn.
Duration estimateDuration(
  Iterable<(TextSize size, int speed)> lines,
  LessonSettings settings, {
  required int characterCount,
}) {
  final body = [...lines];
  if (body.every((line) => line.$1.sentences == 0)) return Duration.zero;
  final exam = settings.exam;
  final announced = {
    for (final MapEntry(:key, :value)
        in exam.announcements(characterCount).entries)
      key: (measureText(value, tags: settings.tags), settings.speed),
  };
  var total = Duration.zero;
  var isFirst = true;
  var tagPause = 0;
  var questionTime = 0;
  void rest(int milliseconds) {
    total += Duration(
      milliseconds: questionTime > 0
          ? questionTime
          : tagPause > 0
          ? tagPause
          : milliseconds,
    );
    tagPause = questionTime = 0;
    isFirst = false;
  }

  int gap() => isFirst ? settings.edgePauseMs : settings.turnPauseMs;
  void say(Iterable<(TextSize, int)> lines) {
    for (final (size, speed) in lines) {
      tagPause += size.pauseBeforeMs;
      if (size.sentences == 0) continue;
      rest(gap());
      total += _reading(size, speed, settings);
      tagPause = size.pauseAfterMs;
    }
  }

  void beep() {
    if (!exam.hasBeep) return;
    rest(gap());
    total += beepLength;
  }

  beep();
  say([?announced[LessonPart.intro], ?announced[LessonPart.question]]);
  questionTime = exam.questionTime * Duration.millisecondsPerSecond;
  for (var play = 1; play <= exam.playCount; play++) {
    if (play > 1) say([?announced[LessonPart.again]]);
    say(body);
  }
  beep();
  rest(settings.edgePauseMs);
  return total;
}
