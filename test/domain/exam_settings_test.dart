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
    String after(String text, int seconds) =>
        edited(text)
            .copyWith(questionSeconds: seconds)
            .texts[LessonPart.question]!;

    test('đổi thời gian thì số giây cũ có đúng một chỗ được đổi theo, chữ khác '
        'giữ nguyên', () {
      for (final (before, now) in [
        (
          'You now have 30 seconds to look at the questions carefully.',
          'You now have 20 seconds to look at the questions carefully.',
        ),
        ('Take a 30-second break.', 'Take a 20-second break.'),
        ('You have {digits:30} seconds.', 'You have {digits:20} seconds.'),
        // Số khác không phải số giây thì không đụng tới.
        (
          'Look at questions 26 to 30. You have 30 seconds.',
          'Look at questions 26 to 30. You have 20 seconds.',
        ),
        (
          'You have 30 seconds, then 5 seconds.',
          'You have 20 seconds, then 5 seconds.',
        ),
      ]) {
        expect(after(before, 20), now);
      }
    });

    test('kéo qua lại, kể cả qua 0, vẫn đúng số cuối cùng', () {
      var exam = edited('Read. You have 30 seconds!');
      for (final seconds in [25, 0, 5, 120, 60, 20]) {
        exam = exam.copyWith(questionSeconds: seconds);
      }
      expect(exam.texts[LessonPart.question], 'Read. You have 20 seconds!');
    });

    test('không có số giây, để trống, hoặc không đổi chắc chắn được thì để '
        'nguyên', () {
      for (final text in [
        '',
        'Read the questions.',
        'Look at questions 21 to 30.',
        'You have 45 seconds.',
        'You have 30 seconds. Yes, 30 seconds.',
        'You have thirty seconds.',
        'You have 130 seconds.',
        'You have half a minute.',
      ]) {
        expect(after(text, 20), text);
      }
    });

    test('nói thời gian khác thanh trượt thì biết để cảnh báo, kể cả viết bằng '
        'chữ hay bằng phút', () {
      for (final (text, seconds) in [
        ('You have 30 seconds.', 30),
        ('You have {digits:30} seconds.', 30),
        ('You have thirty seconds.', 30),
        ('You have forty-five seconds.', 45),
        ('You have one hundred and twenty seconds.', 120),
        ('You have a hundred seconds.', 100),
        ('You have 1 minute.', 60),
        ('You have one minute.', 60),
        ('You have a minute.', 60),
        ('You have half a minute.', 30),
        ('You have two minutes.', 120),
        ('You have 1 minute and 30 seconds.', 90),
        ('You have a minute and a half.', 90),
        ('You have one and a half minutes.', 90),
        ('You have 1.5 minutes.', 90),
      ]) {
        expect(edited(text, seconds).hasUnclearSeconds, isFalse, reason: text);
        expect(edited(text, 20).hasUnclearSeconds, isTrue, reason: text);
      }
      for (final text in [
        '',
        'Read the questions.',
        'Look at questions 21 to 30.',
        'Read part two at 7:30.',
      ]) {
        expect(edited(text, 20).hasUnclearSeconds, isFalse, reason: text);
      }
      // Không có phần này thì không có gì để lệch.
      expect(edited('You have 30 seconds.', 0).hasUnclearSeconds, isFalse);
      expect(
        edited(
          'You have 30 seconds.',
          20,
        ).copyWith(enabled: false).hasUnclearSeconds,
        isFalse,
      );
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

    // Đặt 30 giây, viết câu, kéo xuống 20 giây. Câu thứ hai null là giữ nguyên.
    for (final (before, now, warns) in <(String, String?, bool)>[
      // Có tối đa ba từ giữa số và đơn vị.
      (
        'You have 30 more seconds to check your answers.',
        'You have 20 more seconds to check your answers.',
        false,
      ),
      ('You have 30 extra seconds.', 'You have 20 extra seconds.', false),
      ('Take 30 full seconds.', 'Take 20 full seconds.', false),
      ('Take 30 whole, quiet seconds.', null, true),
      ('30 long quiet extra secs!', '20 long quiet extra secs!', false),
      ('Take 30 very long quiet extra seconds.', null, true),
      ('A 30-second pause.', 'A 20-second pause.', false),
      ('You have 30seconds.', 'You have 20seconds.', false),
      ('You have 30s.', 'You have 20s.', false),
      ('YOU HAVE 30 MORE SECONDS', 'YOU HAVE 20 MORE SECONDS', false),
      ('{digits:30} more seconds.', '{digits:20} more seconds.', false),
      (
        'Read the 30 questions. You have 30 more seconds.',
        'Read the 30 questions. You have 20 more seconds.',
        false,
      ),
      (
        'You have 30 questions and 30 seconds.',
        'You have 30 questions and 20 seconds.',
        false,
      ),
      // Dấu sở hữu, dấu câu dính liền.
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
      ('You have thirty seconds’ reading time.', null, true),
      ('You have one minute’s preparation time.', null, true),
      ("You have one minute's preparation time.", null, true),
      ('You have 30 sec\u00ADonds.', 'You have 20 sec\u00ADonds.', false),
      ('You have 30 seco\u00ADnds.', null, true),
      ('You have 30 **seconds**.', null, true),
      ('You have 30,000 seconds.', null, true),
      ('You have .30 seconds.', null, true),
      ('Look at Q30 seconds before the end.', null, true),
      // Từ dài hơn không phải là đơn vị.
      ('Security: 30 is the minimum in secondary school.', null, false),
      // Số khác không bị đụng tới.
      ('Look at questions 1 to 5.', null, false),
      ('Look at questions 21 to 30.', null, false),
      ('This is Part 30.', null, false),
      ('Look for names in the 30 questions.', null, false),
      ('Look at questions 21 to 30 for the second time.', null, true),
      ('Look at questions 21 to 30 for several seconds.', null, true),
      ('Look at Part 30 in the second section.', null, true),
      ('Look at questions 21 to 30, seconds matter.', null, true),
      // Không đổi chắc chắn được thì cảnh báo.
      ('You have thirty more seconds.', null, true),
      ('You have 30 seconds, thirty seconds.', null, true),
      ('You have 30 (thirty) seconds.', null, true),
      ('You have {say:30|thirty} seconds.', null, true),
      ('You have 10-30 seconds.', null, true),
      ('You have 1:30 seconds.', null, true),
      ('You have 30 and a half seconds.', null, true),
      ('You have half a minute.', null, true),
      ('You have 1 and a half minutes.', null, true),
      ('You have 1 minute 30 seconds.', null, true),
      ('You have a few seconds.', null, true),
      ('Read them in under a minute.', null, true),
      ('Wait a second.', null, true),
    ]) {
      test('30 xuống 20 giây: "$before"', () {
        final exam = edited(before).copyWith(questionSeconds: 20);
        expect(exam.texts[LessonPart.question], now ?? before);
        expect(exam.hasUnclearSeconds, warns);
      });
    }

    test(
      'ghép mọi kiểu viết: hoặc đổi đúng số, hoặc cảnh báo, không bao giờ im '
      'lặng khi lệch',
      () {
        const numbers = ['30', '{digits:30}', 'thirty', 'half a'];
        const gaps = [
          '', 'more', 'full extra', 'very long quiet', 'of your', //
        ];
        const spaces = [
          ' ', '  ', '-', '\u2011', '\u00A0', '\u202F', '\u2009', '\n', '\t', //
          '\u200B', '\u2060', '',
        ];
        const units = [
          'seconds', 'second', 'secs', 'sec', 'minutes', 'minute', 'mins', //
          'min', 'SECONDS', 'Minutes', 's',
        ];
        const usualTails = [
          '',
          "'",
          '’',
          '.',
          ',',
          '!',
          '?',
          ';',
          ':',
          ')',
          ']',
          '"',
          '”',
          '…', //
          ' to read', "' time", '’ time', ' – go', '\u00A0now',
        ];
        const tails = [
          ...usualTails,
          "'s",
          '’s',
          'ʼ',
          'ʼs',
          'ʹ',
          '`',
          '´',
          '*',
          '**',
          '_', //
          '~', '-', '-long', '\u2011long', '–', '—', '/', '|', '}', '>', '%',
          '\u00AD', '\u200B', '\u200Bnow', '\u2060', '\u0301', '1', '/minute',
          ' and 5 more', ', 7', ' and a half', ' (max)', '\n',
        ];
        const starts = ['You have ', '(', 'Q'];
        var silent = 0;
        var total = 0;
        for (final number in numbers) {
          for (final gap in gaps) {
            for (final space in spaces) {
              for (final unit in units) {
                for (final tail in tails) {
                  for (final start in starts) {
                    // Dính liền chữ với chữ thì không còn là đơn vị.
                    if (space.isEmpty && (gap.isNotEmpty || number != '30')) {
                      continue;
                    }
                    // "s" chỉ là giây khi viết liền sau số.
                    if (unit == 's' && (space.isNotEmpty || number != '30')) {
                      continue;
                    }
                    final middle = gap.isEmpty ? space : '$space$gap$space';
                    String write(String number) =>
                        '$start$number$middle$unit$tail';
                    final before = write(number);
                    final exam = edited(before).copyWith(questionSeconds: 20);
                    final now = exam.texts[LessonPart.question]!;
                    total++;
                    if (now == before) {
                      if (exam.hasUnclearSeconds) continue;
                      silent++;
                      if (silent <= 20) printOnFailure('im lặng: "$before"');
                      continue;
                    }
                    expect(now, write(number.replaceFirst('30', '20')));
                    expect(unit.toLowerCase(), startsWith('s'), reason: before);
                  }
                }
              }
            }
          }
        }
        expect(total, greaterThan(100000));
        expect(silent, 0);

        // Cách viết thường gặp thì phải đổi được, không chỉ cảnh báo.
        for (final number in ['30', '{digits:30}']) {
          for (final gap in ['', 'more ', 'full extra ']) {
            for (final tail in usualTails) {
              final before = 'You have $number ${gap}seconds$tail';
              final exam = edited(before).copyWith(questionSeconds: 20);
              expect(
                exam.texts[LessonPart.question],
                before.replaceFirst('30', '20'),
              );
              expect(exam.hasUnclearSeconds, isFalse, reason: before);
            }
          }
        }
      },
    );

    test('chỉ im lặng khi mọi thời gian trong câu đúng bằng thanh trượt', () {
      for (final (text, seconds, warns) in [
        ('You have thirty more seconds.', 30, false),
        ('You have one more minute.', 60, false),
        ('You have one full minute.', 60, false),
        ('You have 1 and a half minutes.', 90, false),
        ('You have one minute, thirty seconds.', 90, false),
        ('You have half a minute.', 60, true),
        ('You have a few minutes.', 60, true),
        ('You have a quarter of a minute.', 60, true),
        ('You have a minute and a quarter.', 60, true),
        ('You have 1 and a half minutes.', 30, true),
        ('You have 1:30 seconds.', 30, true),
        ('You have two hundred and thirty seconds.', 30, true),
      ]) {
        expect(edited(text, seconds).hasUnclearSeconds, warns, reason: text);
      }
    });

    test('đổi phần khác của cấu trúc không đụng tới câu', () {
      final exam = edited('You have 30 seconds.');
      expect(exam.copyWith(plays: 3).texts, exam.texts);
    });
  });
}
