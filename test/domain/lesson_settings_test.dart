import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:text_prep/text_prep.dart';

void main() {
  test('ghi rồi đọc lại giữ nguyên mọi giá trị chọn được', () {
    for (var speed = minSpeed; speed <= maxSpeed; speed += speedStep) {
      final settings = LessonSettings(
        speed: speed,
        sentencePauseMs: 0,
        turnPauseMs: maxTurnPauseMs,
        edgePauseMs: 1300,
      );
      expect(LessonSettings.parse(settings.toJson()), settings);
    }
  });

  test('phần thiếu hoặc hỏng thì lấy mặc định, ngoài khoảng thì kẹp lại', () {
    const standard = LessonSettings();
    for (final json in [
      '',
      'null',
      '[]',
      '{"speed":0.9}',
      '{"speedPercent":"90","turnPauseMs":null}',
    ]) {
      expect(LessonSettings.parse(json), standard, reason: json);
    }
    expect(
      LessonSettings.parse(
        '{"speedPercent":300,"sentencePauseMs":-5,"turnPauseMs":99999,'
        '"edgePauseMs":1240}',
      ),
      const LessonSettings(
        speed: 120,
        sentencePauseMs: 0,
        turnPauseMs: 5000,
        edgePauseMs: 1200,
      ),
    );
    // Lệch một chút vì số thập phân thì về đúng nấc.
    expect(LessonSettings.parse('{"speedPercent":84.99999}').speed, 85);
  });

  test('ba mẫu: A2 chậm 0.85x nghỉ câu 1 giây, B1 0.95x, B2+ 1.0x nghỉ ngắn; '
      'giữ nghỉ đầu và cuối bài', () {
    const mine = LessonSettings(edgePauseMs: 2000);
    LessonSettings of(LessonPreset preset) => preset.applyTo(mine);
    expect(
      (of(LessonPreset.a2).speed, of(LessonPreset.a2).sentencePauseMs),
      (85, 1000),
    );
    expect(of(LessonPreset.b1).speed, 95);
    expect(of(LessonPreset.b2).speed, 100);
    expect(of(LessonPreset.b2).sentencePauseMs, lessThan(400));
    for (final preset in LessonPreset.values) {
      expect(of(preset).edgePauseMs, 2000);
      expect(LessonSettings.parse(of(preset).toJson()), of(preset));
    }
  });

  group('tốc độ của nhân vật', () {
    test('lệch tối đa 0.15 và luôn trong 0.7–1.2, với mọi tốc độ chung', () {
      for (var speed = minSpeed; speed <= maxSpeed; speed += speedStep) {
        final settings = LessonSettings(speed: speed);
        for (var wanted = 0; wanted <= 200; wanted += speedStep) {
          final actual = LessonTuning(settings).withSpeed(1, wanted).speedOf(1);
          expect((actual - speed).abs(), lessThanOrEqualTo(15));
          expect(actual, inInclusiveRange(70, 120));
          expect(actual % speedStep, 0);
        }
        // Độ lệch hỏng trong DB cũng không vượt được.
        for (final offset in [-999, 999]) {
          final actual = settings.speedOf(offset);
          expect((actual - speed).abs(), lessThanOrEqualTo(15));
          expect(actual, inInclusiveRange(70, 120));
        }
      }
    });

    test('đổi tốc độ chung: nhân vật giữ độ lệch, chạm biên rồi về thì như cũ; '
        'người khác và đoạn văn theo tốc độ chung', () {
      final tuning = LessonTuning(const LessonSettings()).withSpeed(1, 90);
      LessonTuning at(int speed) =>
          tuning.withSettings(tuning.settings.copyWith(speed: speed));
      expect(at(110).speedOf(1), 100);
      expect(at(75).speedOf(1), 70);
      expect(at(100), tuning);
      expect(at(100).speedOf(1), 90);
      expect(at(110).speedOf(2), 110);
      expect(at(110).speedOf(null), 110);
    });

    test('chỉnh về bằng tốc độ chung là bỏ phần riêng', () {
      final tuning = LessonTuning(const LessonSettings(), {1: 10, 2: 0});
      expect(
        tuning.withSpeed(1, 100),
        LessonTuning(const LessonSettings(), {1: 0, 2: 0}),
      );
    });
  });

  test('cách đọc tag: mặc định gộp chữ lặp khi đánh vần, không gộp số, số 0 là '
      '"oh"; ghi rồi đọc lại, mẫu cấp độ không đụng tới', () {
    expect(const LessonSettings().tags, const TagOptions());
    expect(LessonSettings.parse('{}').tags, const TagOptions());
    expect(LessonSettings.parse('{"zeroAsOh":"no"}').tags, const TagOptions());
    for (var i = 0; i < 8; i++) {
      final settings = LessonSettings(
        tags: TagOptions(
          doubleLetters: i & 1 == 0,
          doubleDigits: i & 2 == 0,
          zeroAsOh: i & 4 == 0,
        ),
      );
      expect(LessonSettings.parse(settings.toJson()), settings);
      expect(LessonPreset.a2.applyTo(settings).tags, settings.tags);
    }
  });
}
