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
}
