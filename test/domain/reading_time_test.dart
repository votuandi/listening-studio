import 'dart:math';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/exam_settings.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/passage.dart';
import 'package:listening_studio/domain/reading_time.dart';
import 'package:text_prep/text_prep.dart';

Duration estimate(
  List<(TextSize, int)> lines,
  LessonSettings settings, {
  int characterCount = 2,
}) => estimateDuration(lines, settings, characterCount: characterCount);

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
        estimate([(line, 100), (line, 100)], settings),
        const Duration(seconds: 6 + 2 + 6 + 3 * 2),
      );
      expect(
        estimate([(line, 100)], settings),
        const Duration(seconds: 6 + 3 * 2),
      );
    });

    test('nghỉ giữa câu chỉ tính bên trong lượt', () {
      final two = measureText('${'word ' * 7}word. ${'word ' * 6}word.');
      expect((two.words, two.sentences), (15, 2));
      expect(
        estimate([(two, 100), (line, 100)], settings),
        const Duration(milliseconds: 6500 + 2000 + 6000 + 6000),
      );
    });

    test('theo tốc độ của từng người đọc', () {
      const none = LessonSettings(sentencePauseMs: 0, turnPauseMs: 0);
      expect(
        estimate([(line, 75), (line, 120)], none),
        const Duration(seconds: 8 + 5),
      );
    });

    test('lượt không có gì để đọc thì không tính, bài trống là 0', () {
      final dots = measureText('... ?!');
      expect(estimate([], settings), Duration.zero);
      expect(estimate([(dots, 100)], settings), Duration.zero);
      expect(
        estimate([(line, 100), (dots, 100), (line, 100)], settings),
        estimate([(line, 100), (line, 100)], settings),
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
      Duration of(List<String> lines) => estimate([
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

  group('cấu trúc bài thi', () {
    const exam = ExamSettings(
      enabled: true,
      questionSeconds: 20,
      texts: {
        LessonPart.intro: 'One two three.',
        LessonPart.question: 'One two.',
        LessonPart.again: 'One.',
      },
    );
    const settings = LessonSettings(
      turnPauseMs: 1000,
      edgePauseMs: 3000,
      exam: exam,
    );
    // 5 từ là 2 giây.
    final line = measureText('a a a a a.');
    int milliseconds(LessonSettings settings) =>
        estimate([(line, 100)], settings).inMilliseconds;

    test('tính đủ beep, câu dẫn, thời gian đọc câu hỏi và các lần phát', () {
      expect(
        milliseconds(settings),
        3000 +
            500 + // nghỉ đầu bài, beep
            1000 +
            1200 +
            1000 +
            800 +
            20000 + // hai câu dẫn, đọc câu hỏi
            2000 +
            1000 +
            400 +
            1000 +
            2000 + // bài, câu báo, bài
            1000 +
            500 +
            3000,
      );
      expect(
        milliseconds(settings.copyWith(exam: exam.copyWith(enabled: false))),
        3000 + 2000 + 3000,
      );
      expect(estimate([(measureText('...'), 100)], settings), Duration.zero);
    });

    test('500 bài ngẫu nhiên: khớp cách ghép của mixer', () {
      final random = Random(28);
      const texts = [
        '', 'One two.', '[pause 2] One.', 'One. [pause 1.5]', '...', //
        '[pause 3]',
      ];
      String pick() => texts[random.nextInt(texts.length)];
      for (var i = 0; i < 500; i++) {
        final settings = LessonSettings(
          sentencePauseMs: 500,
          turnPauseMs: random.nextInt(3) * 700,
          edgePauseMs: random.nextInt(3) * 900,
          exam: ExamSettings(
            enabled: random.nextInt(8) > 0,
            plays: 1 + random.nextInt(3),
            questionSeconds: random.nextInt(3) * 10,
            beep: random.nextBool(),
            texts: {for (final part in announcedParts) part: pick()},
          ),
        );
        final body = ['Go.', pick(), pick()];
        // Một mẫu mỗi mili giây.
        final timeline = TimelineBuilder(
          sampleRate: 1000,
          pauses: settings.pauses,
        );
        void say(LessonPart part, int play, List<String> lines) {
          for (final (id, text) in lines.indexed) {
            for (final sentence in splitSentences(text)) {
              final read = outlineSentence(sentence);
              final parts = read.parts;
              if (parts.isNotEmpty) {
                timeline
                  ..rest(parts.first.before.inMilliseconds)
                  ..add(
                    part: part,
                    play: play,
                    segmentId: part == LessonPart.body ? id : null,
                    text: read.display,
                    sampleCount: countWords(read.display) * 400,
                  );
              }
              timeline.rest(read.pauseAfter.inMilliseconds);
            }
          }
        }

        final exam = settings.exam;
        final spoken = exam.announcements(2);
        if (exam.hasBeep) timeline.addBeep(500);
        say(LessonPart.intro, 1, [?spoken[LessonPart.intro]]);
        say(LessonPart.question, 1, [?spoken[LessonPart.question]]);
        timeline.addQuestionTime(exam.questionTime * 1000);
        for (var play = 1; play <= exam.playCount; play++) {
          if (play > 1) {
            say(LessonPart.again, play, [?spoken[LessonPart.again]]);
          }
          say(LessonPart.body, play, body);
        }
        if (exam.hasBeep) timeline.addBeep(500);
        expect(
          estimate([
            for (final text in body) (measureText(text), 100),
          ], settings),
          timeline.build().duration,
          reason: '$body ${settings.toJson()}',
        );
      }
    });
  });
}
