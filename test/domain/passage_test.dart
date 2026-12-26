import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/passage.dart';
import 'package:listening_studio/domain/reading_time.dart';
import 'package:text_prep/text_prep.dart';

void main() {
  test('đếm đoạn, câu, từ và thời lượng', () {
    final sentence = '${List.filled(14, 'word').join(' ')}.';
    final paragraph = List.filled(3, sentence).join(' ');
    final passage = Passage('$paragraph\n\n\n$paragraph one\n\n');
    expect(passage.paragraphs, hasLength(2));
    expect(passage.sentenceCount, 7);
    expect(passage.wordCount, 85);
    // 85 từ đọc 34 giây, 5 lần nghỉ giữa câu và 1 lần nghỉ giữa đoạn.
    expect(
      passage.estimatedDuration(const LessonSettings()),
      const Duration(milliseconds: 34000 + 5 * 400 + 800),
    );
  });

  test('đếm lại bài 5.000 từ mỗi lần gõ không làm khựng giao diện', () {
    final text = 'Mr. Smith left at 7 a.m. on Monday, "Bye!" ' * 556;
    Passage(text);
    final watch = Stopwatch()..start();
    expect(Passage(text).sentenceCount, greaterThan(500));
    expect(watch.elapsedMilliseconds, lessThan(200));
  });

  test('chỉ có khoảng trắng là trống', () {
    expect(Passage('').isEmpty, isTrue);
    expect(Passage(' \n\n\t').isEmpty, isTrue);
    expect(Passage('.').isEmpty, isFalse);
  });

  test('bài chỉ có khoảng nghỉ hay dấu câu thì không có gì để đọc', () {
    for (final text in ['', '.', '[pause 3]', '[pause 3]\n\n[pause 1] ...']) {
      expect(Passage(text).isReadable, isFalse, reason: text);
    }
    for (final text in ['Hi', '[pause 3] 5', '{spell:A}', '[pause']) {
      expect(Passage(text).isReadable, isTrue, reason: text);
    }
  });

  test('đúng 5.000 từ vẫn được, 5.001 từ là quá dài', () {
    expect(Passage('word ' * 5000).isTooLong, isFalse);
    expect(Passage('word ' * 5001).isTooLong, isTrue);
  });

  test(
    'thời lượng bằng tổng của từng đoạn đã lưu, kể cả khi câu dính nhau',
    () {
      const settings = LessonSettings(edgePauseMs: 1000);
      for (final text in [
        'Welcome back.How are you?Fine.',
        'Welcome back.How are you?Fine.\n\n...\n\nBye.See you ! - \n',
        ' \n\n One.Two. \n\n\n Three',
      ]) {
        expect(
          Passage(text).estimatedDuration(settings),
          estimateDuration(
            [
              for (final paragraph in splitParagraphs(text))
                (measureText(paragraph), settings.speed),
            ],
            settings,
            characterCount: 0,
          ),
          reason: text,
        );
      }
    },
  );
}
