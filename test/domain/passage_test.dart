import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/passage.dart';

void main() {
  test('đếm đoạn, câu, từ và thời lượng', () {
    final sentence = '${List.filled(14, 'word').join(' ')}.';
    final paragraph = List.filled(3, sentence).join(' ');
    final passage = Passage('$paragraph\n\n\n$paragraph one\n\n');
    expect(passage.paragraphs, hasLength(2));
    expect(passage.sentenceCount, 7);
    expect(passage.wordCount, 85);
    expect(passage.estimatedDuration, const Duration(seconds: 34));
  });

  test('chỉ có khoảng trắng là trống', () {
    expect(Passage('').isEmpty, isTrue);
    expect(Passage(' \n\n\t').isEmpty, isTrue);
    expect(Passage('.').isEmpty, isFalse);
  });

  test('đúng 5.000 từ vẫn được, 5.001 từ là quá dài', () {
    expect(Passage('word ' * 5000).isTooLong, isFalse);
    expect(Passage('word ' * 5001).isTooLong, isTrue);
  });
}
