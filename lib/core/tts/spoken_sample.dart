import 'package:text_prep/text_prep.dart';

import 'tts_backend.dart';

final _readable = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Câu có chữ hoặc số để đọc, không chỉ có dấu câu.
bool isReadable(String sentence) => _readable.hasMatch(sentence);

/// Các câu có chữ để đọc của một lượt thoại hoặc một đoạn, đúng thứ tự.
List<String> readableSentences(String text) =>
    splitSentences(text).where(isReadable).toList();

/// Bản đọc của một câu giáo viên gõ để nghe thử. Ném [TtsTextTooLongException]
/// khi dài hơn một câu của bài, vì câu đang đọc thì không ngắt giữa chừng được.
String spokenSample(String text) {
  if (text.trim().length > maxSentenceLength) {
    throw const TtsTextTooLongException();
  }
  return explain(text);
}
