import 'dart:math';

import 'package:audio_mix/audio_mix.dart' show LessonPart;
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/exam_settings.dart';
import 'package:listening_studio/domain/lesson_check.dart';
import 'package:listening_studio/domain/lesson_settings.dart';

void main() {
  const on = ExamSettings(enabled: true);

  test('cài đặt có từ trước thì cấu trúc bài thi tắt, và ghi ra như cũ', () {
    final old = LessonSettings.parse(
      '{"speedPercent":100,"sentencePauseMs":400,"turnPauseMs":800,'
      '"edgePauseMs":0,"doubleLetters":true,"doubleDigits":false,'
      '"zeroAsOh":true}',
    );
    expect(old, const LessonSettings());
    expect(old.exam.enabled, isFalse);
    expect(old.toJson(), isNot(contains('exam')));
    expect(old.exam.announcements(2), isEmpty);
    expect((old.exam.playCount, old.exam.hasBeep), (1, false));
  });

  test('ghi rồi đọc lại giữ mọi lựa chọn; phần hỏng thì lấy mặc định', () {
    final exam = on
        .copyWith(plays: 3, questionSeconds: 45, beep: false, voiceId: 'af_sky')
        .withText(LessonPart.intro, 'Part 1. “Farm”')
        .withText(LessonPart.again, '');
    final settings = LessonSettings(speed: 90, exam: exam);
    expect(LessonSettings.parse(settings.toJson()), settings);
    expect(
      LessonSettings.parse(
        '{"exam":{"enabled":true,"plays":9,"questionSeconds":-3,"beep":"no",'
        '"texts":{"intro":7,"body":"x"},"voiceId":1}}',
      ).exam,
      on.copyWith(plays: 3, questionSeconds: 0),
    );
    expect(LessonSettings.parse('{"exam":[1]}').exam, const ExamSettings());
  });

  test(
    'câu mẫu tiếng Anh cho đoạn văn và hội thoại; số giây trong câu dẫn luôn '
    'khớp số giây im lặng khi chưa tự sửa',
    () {
      expect(on.announcements(0), {
        LessonPart.intro: 'You will hear a talk.',
        LessonPart.question:
            'You now have 30 seconds to look at the questions.',
        LessonPart.again: 'Now listen again.',
      });
      expect(
        on.announcements(3)[LessonPart.intro],
        'You will hear a conversation between three people.',
      );
      for (var seconds = 5; seconds <= 120; seconds += questionSecondsStep) {
        final exam = on.copyWith(questionSeconds: seconds);
        expect(exam.questionTime, seconds);
        expect(
          exam.announcements(2)[LessonPart.question],
          contains(' $seconds seconds '),
        );
      }
      final edited = on.withText(LessonPart.question, 'Read the questions.');
      expect(
        edited
            .copyWith(questionSeconds: 60)
            .announcements(2)[LessonPart.question],
        'Read the questions.',
      );
      expect(edited.withText(LessonPart.question, null), on);
    },
  );

  test(
    'để trống câu nào thì bỏ câu đó; không có thời gian đọc hay chỉ phát một '
    'lần thì không có câu báo',
    () {
      expect(on.withText(LessonPart.intro, ' \n').announcements(2).keys, [
        LessonPart.question,
        LessonPart.again,
      ]);
      expect(on.copyWith(questionSeconds: 0, plays: 1).announcements(2).keys, [
        LessonPart.intro,
      ]);
    },
  );

  group('bản chốt', () {
    LessonSettings resolve(ExamSettings exam, {int speed = 100}) =>
        LessonSettings(
          speed: speed,
          exam: exam,
        ).resolve(2, announcerId: 'af_sky');

    test('lựa chọn bên trong nhóm đang tắt không đổi gì', () {
      expect(
        resolve(const ExamSettings(plays: 3, voiceId: 'x')),
        const LessonSettings(),
      );
      // Bật mà không có phần nào thì cũng như tắt.
      expect(
        resolve(
          on
              .copyWith(plays: 1, questionSeconds: 0, beep: false)
              .withText(LessonPart.intro, ''),
        ),
        const LessonSettings(),
      );
    });

    test('đổi số lần phát, beep: chỉ ghép lại; bỏ câu dẫn cũng vậy', () {
      final before = resolve(on.copyWith(plays: 3));
      for (final exam in [
        on,
        on.copyWith(plays: 1),
        on.copyWith(beep: false),
        on.copyWith(questionSeconds: 0),
        on.withText(LessonPart.intro, ''),
        const ExamSettings(),
      ]) {
        final after = resolve(exam);
        expect(after.hasSameLayout(before), isFalse);
        expect(after.needsAnnouncing(before), isFalse);
      }
      expect(resolve(on.copyWith(plays: 3)).hasSameLayout(before), isTrue);
    });

    test(
      'câu dẫn mới, giọng khác, tốc độ khác, cách đọc tag khác: phải đọc',
      () {
        final before = resolve(on);
        expect(resolve(on).needsAnnouncing(const LessonSettings()), isTrue);
        expect(
          resolve(on.withText(LessonPart.again, 'Again.'))
              .needsAnnouncing(before),
          isTrue,
        );
        // Đổi số giây thì câu báo số giây đổi theo.
        expect(
          resolve(on.copyWith(questionSeconds: 20)).needsAnnouncing(before),
          isTrue,
        );
        expect(resolve(on, speed: 90).needsAnnouncing(before), isTrue);
        final other = const LessonSettings(exam: on)
            .resolve(2, announcerId: 'am_adam');
        expect(other.needsAnnouncing(before), isTrue);
        expect(other.hasSameLayout(before), isTrue);
      },
    );
  });

  test('kiểm trước khi tạo: tag sai trong câu dẫn cũng bị chặn, lỗi của bài '
      'được báo trước', () async {
    Future<LessonProblem?> check(String line, String announcement) =>
        checkLesson([line], announcements: [announcement]);
    expect(
      await check('Hi.', 'Part {spell:'),
      isA<LessonAnnouncementProblems>(),
    );
    expect(await check('Hi {spell:', '{spell:'), isA<LessonTagProblems>());
    expect(await check('Hi.', 'Part {spell:AB}.'), isNull);
    // Có câu dẫn cũng không thay được nội dung bài.
    expect(await check('...', 'Hi.'), isA<LessonNothingToRead>());
  });

  group('số giây trong câu báo đã sửa', () {
    ExamSettings edited(String text, [int seconds = 30]) => ExamSettings(
      enabled: true,
      questionSeconds: seconds,
      texts: {LessonPart.question: text},
    );

    // Đặt 30 giây, viết câu, kéo xuống 20 giây. Có câu thứ hai là số được đổi và
    // hết lệch; null là không sửa ký tự nào.
    for (final (before, now, warns) in <(String, String?, bool)>[
      // Số liền đơn vị, hoặc cách đúng một từ quen thuộc.
      (
        'You now have 30 seconds to look at the questions carefully.',
        'You now have 20 seconds to look at the questions carefully.',
        false,
      ),
      (
        'You have 30 more seconds to check your answers.',
        'You have 20 more seconds to check your answers.',
        false,
      ),
      ('You have 30 extra seconds.', 'You have 20 extra seconds.', false),
      ('Take 30 full seconds.', 'Take 20 full seconds.', false),
      ('YOU HAVE 30 MORE SECONDS', 'YOU HAVE 20 MORE SECONDS', false),
      ('Take a 30-second break.', 'Take a 20-second break.', false),
      ('You have {digits:30} seconds.', 'You have {digits:20} seconds.', false),
      ('{digits:30} more seconds.', '{digits:20} more seconds.', false),
      ('Go (30 secs)!', 'Go (20 secs)!', false),
      (
        "You have 30 seconds' reading time.",
        "You have 20 seconds' reading time.",
        false,
      ),
      (
        'You have 30 seconds’ reading time.',
        'You have 20 seconds’ reading time.',
        false,
      ),
      (
        'Look at questions 26 to 30. You have 30 seconds.',
        'Look at questions 26 to 30. You have 20 seconds.',
        false,
      ),
      (
        'You have 30 questions and 30 seconds.',
        'You have 30 questions and 20 seconds.',
        false,
      ),
      (
        'You have 30 s to read the questions.',
        'You have 20 s to read the questions.',
        false,
      ),
      ('You have 30\u00A0s.', 'You have 20\u00A0s.', false),
      ('You have 30s.', 'You have 20s.', false),
      (
        "It's Part 2 students' turn. You have 30 seconds.",
        "It's Part 2 students' turn. You have 20 seconds.",
        false,
      ),
      // Số của thứ khác: không sửa.
      ("It's for Part 2 students and Part 2's readers.", null, false),
      ('Part 30 speakers, Part 30 men.', null, false),
      ('Listen to a woman in her 30s.', null, true),
      ('Listen to a song from the 30s.', null, true),
      ('Look at questions 1 to 5.', null, false),
      ('Look at questions 21 to 30.', null, false),
      ('This is Part 30.', null, false),
      ('Look for names in the 30 questions.', null, false),
      ('Security: 30 is the minimum in secondary school.', null, false),
      (
        'You have 30 questions with just seconds’ thinking time for each.',
        null,
        true,
      ),
      ('Answer 30 questions seconds later.', null, true),
      ('Look at questions 21 to 30 for the second time.', null, true),
      ('Look at questions 21 to 30 for several seconds.', null, true),
      ('Look at Part 30 in the second section.', null, true),
      ('Listen to Part 30 second.', null, true),
      ('Look at questions 21 to 30, seconds matter.', null, true),
      ('Look at questions 21 to 30\nSeconds matter.', null, true),
      ('Look at Q30 seconds before the end.', null, true),
      ('Visit 30 sec\u00ADondary schools.', null, true),
      // Có nhắc thời gian mà không sửa chắc chắn được: chỉ cảnh báo.
      ('Take 30 very long seconds.', null, true),
      ('Take 30 quiet seconds.', null, true),
      ('You have 30seconds.', null, true),
      ('You have 30 **seconds**.', null, true),
      ('You have 30 seco\u00ADnds.', null, true),
      ('You have 30 (thirty) seconds.', null, true),
      ('You have {say:30|thirty} seconds.', null, true),
      ('You have 30 seconds. Yes, 30 seconds.', null, true),
      ('You have 30 seconds, then 5 seconds.', null, true),
      (
        'You have 30 seconds to read and another 30 seconds to check your '
            'answers.',
        null,
        true,
      ),
      ('You have 30 s to read and 30 seconds to check.', null, true),
      ('You have 30 seconds to read and 1 m to check.', null, true),
      ('You have 30 seconds. The test takes an hour.', null, true),
      ('You have 1 m.', null, true),
      ('You have 2m.', null, true),
      ('You have thirty s.', null, true),
      ('You have 10 to 30 seconds.', null, true),
      ('You have 10-30 seconds.', null, true),
      ('You have 1:30 seconds.', null, true),
      ('You have .30 seconds.', null, true),
      ('You have 30,000 seconds.', null, true),
      ('You have 130 seconds.', null, true),
      ('You have 99999999999999999999 seconds.', null, true),
      ('You have 45 seconds.', null, true),
      ('You have 30 and a half seconds.', null, true),
      ('You have 30 seconds and a half.', null, true),
      ('You have 30 minutes.', null, true),
      ('You have 1 minute 30 seconds.', null, true),
      ('You have thirty seconds.', null, true),
      ('You have thirty more seconds.', null, true),
      ('You have thirty seconds’ reading time.', null, true),
      ('You have 1 minute.', null, true),
      ('You have one minute’s preparation time.', null, true),
      ("You have one minute's preparation time.", null, true),
      ('You have half a minute.', null, true),
      ('You have a few seconds.', null, true),
      ('Listen a second time.', null, true),
      ('', null, false),
      ('Read the questions.', null, false),
    ]) {
      test('30 xuống 20 giây: "$before"', () {
        final exam = edited(before).copyWith(questionSeconds: 20);
        expect(exam.texts[LessonPart.question], now ?? before);
        expect(exam.hasUnclearSeconds, warns);
      });
    }

    test(
      'chỉ thôi cảnh báo khi câu nói đúng một thời gian, bằng thanh trượt',
      () {
        for (final (text, seconds, warns) in [
          ('You have 30 seconds.', 30, false),
          ('You have 30 seconds. Yes, 30 seconds.', 30, true),
          (
            'You have 30 seconds to read and another 30 seconds to check your '
                'answers.',
            30,
            true,
          ),
          ('You have 30 s to read and 30 seconds to check.', 30, true),
          ('You have 30 s.', 30, false),
          ('You have thirty more seconds.', 30, false),
          ('You have forty-five seconds’ time.', 45, false),
          ('You have half a minute.', 30, false),
          ('You have 1 minute.', 60, false),
          ('You have one more minute.', 60, false),
          ("You have one minute's time.", 60, false),
          ('You have two minutes.', 120, false),
          ('You have half a minute.', 60, true),
          ('You have a few minutes.', 60, true),
          ('You have a quarter of a minute.', 60, true),
          ('You have one minute and a half.', 60, true),
          ('You have one minute thirty.', 60, true),
          ('You have one minute, thirty seconds.', 60, true),
          ('You have 1 and a half minutes.', 30, true),
          ('You have one and a half minutes.', 30, true),
          ('You have 1:30 seconds.', 30, true),
          ('You have one hundred and twenty seconds.', 20, true),
          ('You have one point five seconds.', 5, true),
          ('You have ten to thirty seconds.', 30, true),
        ]) {
          expect(edited(text, seconds).hasUnclearSeconds, warns, reason: text);
        }
        // Tắt phần này thì không có gì để lệch.
        expect(edited('You have 30 seconds.', 0).hasUnclearSeconds, isFalse);
        expect(
          edited(
            'You have 30 seconds.',
            20,
          ).copyWith(enabled: false).hasUnclearSeconds,
          isFalse,
        );
      },
    );

    test(
      'câu ghép ngẫu nhiên: hoặc y nguyên, hoặc chỉ khác con số của cụm chắc '
      'chắn; lệch mà không đổi thì luôn cảnh báo',
      () {
        const close = {
          'more', 'extra', 'full', 'whole', 'additional', 'further', 'short', //
        };
        const seconds = {'seconds', 'secs', 'sec', 'SECONDS'};
        const units = {
          ...seconds, 'second', 'minute', 'minutes', 'min', 'mins', '30s', //
          '30seconds',
        };
        const words = [
          '30', '30', '30', '{digits:30}', 'thirty', '5', 'one', 'half', 'a', //
          'and', 'to', 'the', 'with', 'just', 'questions', 'Part', 'minimum',
          'secondary', 'second-hand', ...close, ...units,
        ];
        const tails = [
          '', '', '', '', "'", '’', "'s", '’s', 'ʼ', '.', ',', '!', '?', ':', //
          ';', ')', '”', '*', '**', '_', '/', '…', '\u00AD', '\u200B', '\u0301',
          ' –', '—', '%',
        ];
        const spaces = [
          ' ', ' ', ' ', ' ', '  ', '-', '\u2011', '\u00A0', '\u202F', '\n', //
          '\u200B',
        ];
        const starts = ['', '', '', '', '(', '“', '*', '_', '.', '1:'];
        final random = Random(28);
        T pick<T>(List<T> values) => values[random.nextInt(values.length)];
        var changed = 0;
        for (var run = 0; run < 200000; run++) {
          // Nửa số câu không có dấu lạ, để đủ câu đổi được.
          final isClean = run.isEven;
          final chosen = [
            for (var i = 0; i < 2 + random.nextInt(6); i++) pick(words),
          ];
          final parts = [
            for (final word in chosen)
              (
                start: isClean ? '' : pick(starts),
                word: word,
                tail: isClean ? '' : pick(tails),
              ),
          ];
          final gaps = [for (final _ in parts) isClean ? ' ' : pick(spaces)];
          String write([int? at]) => [
            for (final (i, part) in parts.indexed)
              '${part.start}'
                  '${i == at ? part.word.replaceFirst('30', '20') : part.word}'
                  '${part.tail}${i == parts.length - 1 ? '' : gaps[i]}',
          ].join();
          final before = write();
          final exam = edited(before).copyWith(questionSeconds: 20);
          final now = exam.texts[LessonPart.question]!;
          // "second-hand" cũng có chữ "second" đứng riêng.
          final mentions = chosen
              .where((w) => units.contains(w) || w == 'second-hand')
              .length;
          if (now == before) {
            expect(exam.hasUnclearSeconds, mentions > 0, reason: before);
            continue;
          }
          changed++;
          final at = [
            for (final (i, word) in chosen.indexed)
              if (word.contains('30') && now == write(i)) i,
          ].single;
          expect(mentions, 1, reason: before);
          expect(exam.hasUnclearSeconds, isFalse, reason: before);
          if (chosen[at] == '30s') continue;
          expect(chosen[at], anyOf('30', '{digits:30}'), reason: before);
          final next = close.contains(chosen[at + 1]) ? at + 2 : at + 1;
          expect(
            seconds.contains(chosen[next]) ||
                chosen[next].startsWith('second') && gaps[next - 1] != ' ',
            isTrue,
            reason: before,
          );
          expect(
            [
              for (var i = at; i < next; i++)
                parts[i].tail + parts[i + 1].start,
            ],
            everyElement(isEmpty),
            reason: before,
          );
        }
        expect(changed, greaterThan(500));
      },
    );

    test('hai thời gian trong một câu: luôn giữ y nguyên và cảnh báo', () {
      const times = [
        '30 seconds', '30 more seconds', '30 seconds’', "30 seconds'", '30s', //
        '30 s', '30\u00A0s', '30-second', '{digits:30} seconds', '30 secs',
        '30 m', '1m', '1 minute', 'one minute', 'half a minute', 'a minute',
        'thirty seconds', 'a few seconds', '2 hours', 'an hour', '1 hr',
        '20 seconds', '20 s', 'just seconds',
      ];
      const joins = [
        ' ', ', ', '. ', ' and ', ' to read and another ', ' or ', '\n', //
        ' to read. Then you have ', ' – ', '; ', ' (', '\u00A0then ',
      ];
      for (final first in times) {
        for (final join in joins) {
          for (final second in times) {
            for (final end in ['', '.', ' to check your answers.']) {
              final text = 'You have $first$join$second$end';
              for (final (from, to) in [(30, 20), (60, 30), (30, 60)]) {
                final exam = edited(text, from).copyWith(questionSeconds: to);
                expect(exam.texts[LessonPart.question], text);
                expect(exam.hasUnclearSeconds, isTrue, reason: text);
              }
            }
          }
        }
      }
    });

    test('số đứng trước danh từ khác không bao giờ đổi', () {
      const between = [
        '', 'with just ', 'in ', 'and a few ', 'answered in ', 'for ', //
      ];
      const nouns = ['questions', 'people', 'pictures', 'points', 'minutes'];
      const ends = ['seconds', 'seconds’ time', "seconds' time", 'a second'];
      for (final number in ['30', '{digits:30}']) {
        for (final adjective in ['', 'more ', 'short ']) {
          for (final noun in nouns) {
            for (final middle in between) {
              for (final end in ends) {
                final text = 'You have $number $adjective$noun $middle$end.';
                final exam = edited(text).copyWith(questionSeconds: 20);
                expect(exam.texts[LessonPart.question], text);
                expect(exam.hasUnclearSeconds, isTrue, reason: text);
              }
            }
          }
        }
      }
    });

    test('kéo qua lại, kể cả qua 0, vẫn đúng số cuối cùng', () {
      var exam = edited('Read. You have 30 seconds!');
      for (final seconds in [25, 0, 5, 120, 60, 20]) {
        exam = exam.copyWith(questionSeconds: seconds);
      }
      expect(exam.texts[LessonPart.question], 'Read. You have 20 seconds!');
    });

    test('mẫu cấp độ và mặc định cho bài mới giữ câu khớp với thời gian', () {
      final settings = LessonSettings(
        exam: edited('You have 30 seconds, class.')
            .copyWith(questionSeconds: 20),
      );
      final a2 = LessonPreset.a2.applyTo(settings);
      final copied = LessonSettings.parse(a2.toJson()).exam;
      expect(copied.texts[LessonPart.question], 'You have 20 seconds, class.');
      expect(copied.questionTime, 20);
      expect(copied.hasUnclearSeconds, isFalse);
    });

    test('đổi phần khác của cấu trúc không đụng tới câu', () {
      final exam = edited('You have 30 seconds.');
      expect(exam.copyWith(plays: 3).texts, exam.texts);
    });
  });
}
