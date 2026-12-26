import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/reading_time.dart';

void main() {
  test('đếm từ theo mọi loại khoảng trắng', () {
    expect(countWords(''), 0);
    expect(countWords(' \n '), 0);
    expect(countWords("It's 9:30."), 2);
    expect(countWords('  one  two\n\nthree\tfour\u00A0five '), 5);
    expect(countWords('chợ sáng'), 2);
  });

  group('thời lượng ước tính', () {
    const settings = LessonSettings(
      sentencePauseMs: 500,
      turnPauseMs: 2000,
      edgePauseMs: 3000,
    );
    // 15 từ là 6 giây ở 1.0x.
    final line = measureText('${'word ' * 14}word.');

    test('gồm đọc, nghỉ giữa lượt, nghỉ đầu và cuối', () {
      expect(
        estimateDuration([(line, 100), (line, 100)], settings),
        const Duration(seconds: 6 + 2 + 6 + 3 * 2),
      );
      expect(
        estimateDuration([(line, 100)], settings),
        const Duration(seconds: 6 + 3 * 2),
      );
    });

    test('nghỉ giữa câu chỉ tính bên trong lượt', () {
      final two = measureText('${'word ' * 7}word. ${'word ' * 6}word.');
      expect(two, (words: 15, sentences: 2));
      expect(
        estimateDuration([(two, 100), (line, 100)], settings),
        const Duration(milliseconds: 6500 + 2000 + 6000 + 6000),
      );
    });

    test('theo tốc độ của từng người đọc', () {
      const none = LessonSettings(sentencePauseMs: 0, turnPauseMs: 0);
      expect(
        estimateDuration([(line, 75), (line, 120)], none),
        const Duration(seconds: 8 + 5),
      );
    });

    test('lượt không có gì để đọc thì không tính, bài trống là 0', () {
      final dots = measureText('... ?!');
      expect(estimateDuration([], settings), Duration.zero);
      expect(estimateDuration([(dots, 100)], settings), Duration.zero);
      expect(
        estimateDuration([(line, 100), (dots, 100), (line, 100)], settings),
        estimateDuration([(line, 100), (line, 100)], settings),
      );
    });
  });
}
