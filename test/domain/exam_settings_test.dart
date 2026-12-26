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

  test('câu dẫn tự viết giữ nguyên từng ký tự qua mọi thay đổi cài đặt', () {
    final random = Random(28);
    // Câu của các vòng review, rồi chuỗi bất kỳ.
    final samples = [
      'You have 30 seconds to look at the questions.',
      'You have {digits:30} more seconds.',
      'You have 30 questions with just seconds’ thinking time for each.',
      'You have 30 seconds to read and another 30 to check.',
      'You have 30 s to read, then 1:00 to check.',
      '  Hai  dấu cách, xuống\ndòng, "ngoặc" \\ và \u200B.  ',
      'Read${' ' * 5000}silently.',
      for (var i = 0; i < 2000; i++)
        String.fromCharCodes([
          for (var n = random.nextInt(40); n >= 0; n--)
            switch (random.nextInt(4)) {
              0 => 0x30 + random.nextInt(10),
              1 => 0x20 + random.nextInt(0x5F),
              2 => 0xA0 + random.nextInt(0x2000),
              _ => ' 30 seconds'.codeUnitAt(random.nextInt(11)),
            },
        ]),
    ];
    for (final text in samples) {
      var settings = LessonSettings(
        exam: ExamSettings(
          enabled: true,
          texts: {for (final part in announcedParts) part: text},
        ),
      );
      for (var step = 0; step < 6; step++) {
        final exam = settings.exam;
        settings = switch (random.nextInt(5)) {
          0 => LessonPreset.a2.applyTo(settings),
          1 => LessonSettings.parse(settings.toJson()),
          2 => settings.copyWith(
            exam: exam.copyWith(plays: 1 + random.nextInt(maxPlays)),
          ),
          3 => settings.copyWith(exam: exam.copyWith(beep: !exam.beep)),
          _ => settings.copyWith(
            exam: exam.copyWith(
              questionSeconds: random.nextInt(maxQuestionSeconds + 1),
            ),
          ),
        };
        for (final part in announcedParts) {
          expect(settings.exam.texts[part], text);
        }
      }
    }
  });

  test('chỉ nhắc kiểm thời gian khi câu báo tự viết được đọc', () {
    final own = on.withText(LessonPart.question, 'You have a minute.');
    expect(own.hasOwnQuestion, isTrue);
    expect(on.hasOwnQuestion, isFalse);
    expect(own.withText(LessonPart.question, null).hasOwnQuestion, isFalse);
    expect(own.withText(LessonPart.question, ' ').hasOwnQuestion, isFalse);
    expect(own.copyWith(questionSeconds: 0).hasOwnQuestion, isFalse);
    expect(own.copyWith(enabled: false).hasOwnQuestion, isFalse);
  });
}
