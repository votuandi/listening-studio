import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/passage.dart';
import 'package:listening_studio/domain/reading_time.dart';
import 'package:text_prep/text_prep.dart';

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
      expect((two.words, two.sentences), (15, 2));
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

  group('bài có tag', () {
    const settings = LessonSettings(
      sentencePauseMs: 500,
      turnPauseMs: 2000,
      edgePauseMs: 3000,
    );

    test('đếm từ như trong transcript', () {
      expect(countLessonWords('My name is {spell:WALLACE}. [pause 3]'), 4);
      expect(countLessonWords('Call {digits:0912 345 678} now.'), 5);
      expect(countLessonWords('{say:read|red red red} it'), 2);
      expect(countLessonWords('[pause 5]'), 0);
      final size = measureText('One. [pause 3] {spell:AB} [pause 2]');
      expect((size.words, size.sentences), (2, 2));
    });

    test('[pause N] thay cho nghỉ câu, nghỉ lượt và nghỉ cuối bài như lúc '
        'ghép', () {
      Duration of(List<String> lines) => estimateDuration([
        for (final line in lines) (measureText(line), 100),
      ], settings);
      // Mỗi từ 0,4 giây.
      expect(of(['One. Two.']).inMilliseconds, 3000 + 400 + 500 + 400 + 3000);
      expect(
        of(['One. [pause 5] Two.']).inMilliseconds,
        3000 + 400 + 5000 + 400 + 3000,
      );
      expect(
        of(['One.', '[pause 5]', 'Two. [pause 1]']).inMilliseconds,
        3000 + 400 + 5000 + 400 + 1000,
      );
      expect(of(['[pause 5]']), Duration.zero);
    });

    test('tính theo cách đọc tag của bài', () {
      const spelled = '{spell:LLLLLL}';
      int milliseconds(String text, TagOptions tags) => estimateLine(
        measureText(text, tags: tags),
        100,
        settings,
      ).inMilliseconds;
      expect(milliseconds(spelled, const TagOptions()), 6 * 400 + 2 * 300);
      expect(
        milliseconds(spelled, const TagOptions(doubleLetters: false)),
        6 * 400 + 5 * 300,
      );
      expect(
        Passage(spelled).estimatedDuration(
          const LessonSettings(tags: TagOptions(doubleLetters: false)),
        ),
        const Duration(milliseconds: 6 * 400 + 5 * 300),
      );
    });

    test('đánh vần tính mỗi chữ cái một tiếng, cộng nhịp 0,3 giây', () {
      final line = measureText('{spell:SMITH}');
      expect(
        estimateLine(line, 100, settings).inMilliseconds,
        5 * 400 + 4 * 300,
      );
    });
  });
}
