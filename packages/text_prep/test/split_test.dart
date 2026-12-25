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

  test('5.000 từ tách dưới 200 ms', () {
    final text = 'Mr. Smith arrived at 7 a.m. on Monday. ' * 625;
    splitSentences(text);
    final watch = Stopwatch()..start();
    expect(splitSentences(text), hasLength(625));
    expect(watch.elapsedMilliseconds, lessThan(200));
  });
}
