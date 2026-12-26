import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

void main() {
  test('dòng trống ngăn đoạn, đoạn giữ cả dòng trống theo sau', () {
    for (final (text, expected) in [
      ('', <String>[]),
      ('One.', ['One.']),
      ('One.\nStill one.', ['One.\nStill one.']),
      ('One.\n\nTwo.', ['One.\n\n', 'Two.']),
      ('One.\r\n\r\nTwo.', ['One.\r\n\r\n', 'Two.']),
      ('One.\n \t\n\n  Two.\n\n', ['One.\n \t\n\n  ', 'Two.\n\n']),
      ('\n\nOne.', ['\n\nOne.']),
      ('\n\n', ['\n\n']),
    ]) {
      expect(splitParagraphs(text), expected);
    }
  });

  test('câu quá 400 ký tự được cắt ở dấu câu, không cắt trong số', () {
    const clause = 'we saw 1,000 birds near the old bridge by the river';
    final long = '${List.filled(20, clause).join(', ')}.';
    final parts = splitSentences(long);
    expect(parts.length, greaterThan(2));
    for (final part in parts) {
      expect(part.length, lessThanOrEqualTo(maxSentenceLength));
      expect(part, startsWith('we saw'));
      expect(part, endsWith(part == parts.last ? 'river.' : 'river,'));
    }
    expect(parts.join(' '), long);
    expect(splitSentences('${'a' * 398} b'), hasLength(1), reason: '400 ký tự');
    expect(splitSentences('${'a' * 398} bc'), hasLength(2));
  });

  test('từ dài vô lý: không cắt đôi emoji hay dấu rời', () {
    for (final unit in ['🙂', 'e\u0302\u0301']) {
      final parts = splitSentences('a${unit * 400}');
      expect(parts.join(), 'a${unit * 400}');
      for (final part in parts.skip(1)) {
        expect(part, startsWith(unit));
      }
    }
  });

  test('dấu nháy trong từ không che dấu hết câu', () {
    expect(splitSentences("It is Tom's. I won't. Then we left."), [
      "It is Tom's.",
      "I won't.",
      'Then we left.',
    ]);
  });
}
