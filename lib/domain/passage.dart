import 'dart:isolate';

import 'package:text_prep/text_prep.dart';

import 'lesson_settings.dart';
import 'reading_time.dart';

/// Số từ tối đa để tạo được âm thanh.
const maxPassageWords = 5000;

/// Một đoạn văn đã tách thành đoạn và câu, chữ giữ nguyên bản gốc.
class Passage {
  /// [tags] là cách đọc tag của bài, để đo sẵn thời lượng.
  Passage(this.text, {TagOptions tags = const TagOptions()})
    : paragraphs = [
        for (final paragraph in splitParagraphs(text))
          if (_sentences(paragraph) case final sentences
              when sentences.isNotEmpty)
            sentences,
      ],
      wordCount = countLessonWords(text),
      tagProblems = countTagProblems(text) {
    _sizes[tags] = _measure(tags);
  }

  /// Đo ngoài main isolate, cho bài dài hơn [maxInstantLength].
  static Future<Passage> measure(String text, TagOptions tags) =>
      Isolate.run(() => Passage(text, tags: tags));

  /// Số ký tự tối đa để đo ngay khi gõ mà không làm chậm khung hình.
  static const maxInstantLength = 2000;

  static List<String> _sentences(String paragraph) => [
    for (final sentence in splitSentences(paragraph))
      if (transcriptText(sentence).trim().isNotEmpty) sentence,
  ];

  final String text;

  /// Các câu của từng đoạn, chữ gốc còn nguyên tag. Bỏ đoạn trống và đoạn chỉ có
  /// `[pause N]`.
  final List<List<String>> paragraphs;
  final int wordCount;

  /// Số tag sai cú pháp.
  final int tagProblems;

  late final int sentenceCount = paragraphs.fold(0, (sum, p) => sum + p.length);

  bool get isEmpty => paragraphs.isEmpty;
  bool get isTooLong => wordCount > maxPassageWords;

  /// Có câu nào để đọc, không chỉ có `[pause N]` và dấu câu.
  bool get isReadable => _sizes.values.first.any((size) => size.isReadable);

  /// Đo từng đoạn như lúc đã lưu, để màn soạn, bảng cài đặt và Thư viện cùng ra
  /// một số.
  final _sizes = <TagOptions, List<TextSize>>{};

  List<TextSize> _measure(TagOptions tags) => [
    for (final paragraph in splitParagraphs(text))
      measureText(paragraph, tags: tags),
  ];

  Duration estimatedDuration(LessonSettings settings) => estimateDuration([
    for (final size in _sizes[settings.tags] ??= _measure(settings.tags))
      (size, settings.speed),
  ], settings);
}

final _endsWithBlankLine = RegExp(r'\n[^\S\n]*\n\s*$');

/// Ghép các đoạn đã lưu về văn bản trong khung soạn, ngược với
/// [splitParagraphs]. Đoạn được thêm từ nơi khác mà không có dòng trống ở cuối
/// thì được thêm một dòng trống.
String joinParagraphs(List<String> paragraphs) {
  final text = StringBuffer();
  for (final (i, paragraph) in paragraphs.indexed) {
    text.write(paragraph);
    if (i < paragraphs.length - 1 && !_endsWithBlankLine.hasMatch(paragraph)) {
      text.write('\n\n');
    }
  }
  return text.toString();
}
