import 'package:text_prep/text_prep.dart';

import 'tts_backend.dart';

/// Bản đọc của một câu giáo viên gõ để nghe thử. Ném [TtsTextTooLongException]
/// khi dài hơn một câu của bài, vì câu đang đọc thì không ngắt giữa chừng được.
String spokenSample(String text) {
  if (text.trim().length > maxSentenceLength) {
    throw const TtsTextTooLongException();
  }
  return explain(text);
}
