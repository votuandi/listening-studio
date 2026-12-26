import 'package:text_prep/text_prep.dart';

import 'tts_backend.dart';

/// Cách đọc một câu giáo viên gõ để nghe thử. Ném [TtsTextTooLongException] khi
/// dài hơn một câu của bài, vì câu đang đọc thì không ngắt giữa chừng được,
/// [TtsTagException] khi có tag sai.
ScriptSentence spokenSample(
  String text, {
  TagOptions options = const TagOptions(),
  Accent accent = Accent.us,
  ReadingDictionary dictionary = ReadingDictionary.empty,
}) {
  if (transcriptText(text).trim().length > maxSentenceLength) {
    throw const TtsTextTooLongException();
  }
  checkTags(text);
  return readSentence(
    text,
    options: options,
    accent: accent,
    dictionary: dictionary,
  );
}

/// Ném [TtsTagException] khi [text] có tag sai.
void checkTags(String text) {
  final problems = countTagProblems(text);
  if (problems > 0) throw TtsTagException(problems);
}
