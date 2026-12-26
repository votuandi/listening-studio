import 'dart:convert';

import 'package:audio_mix/audio_mix.dart' show LessonPart, Pauses;
import 'package:text_prep/text_prep.dart'
    show DictionaryDifference, TagOptions, readsDifferently;

import 'exam_settings.dart';

/// Tốc độ đọc là số nguyên phần trăm (85 là 0.85x), để so sánh và làm khoá cache
/// không dính sai số của số thập phân. Đây là tham số `speed` của model.
const normalSpeed = 100;
const minSpeed = 70;
const maxSpeed = 120;
const speedStep = 5;

/// Tốc độ riêng của nhân vật lệch tối đa chừng này so với tốc độ chung.
const maxSpeedOffset = 15;

/// Khoảng nghỉ dài nhất, mili giây.
const maxSentencePauseMs = 2000;
const maxTurnPauseMs = 5000;
const maxEdgePauseMs = 5000;
const pauseStepMs = 100;

/// Nhịp đọc và cấu trúc của một bài. Giá trị mặc định là nhịp của mọi bài có trước khi chỉnh
/// được, nên không đổi: bài cũ sẽ bị coi là cần tạo lại.
class LessonSettings {
  const LessonSettings({
    this.speed = normalSpeed,
    this.sentencePauseMs = 400,
    this.turnPauseMs = 800,
    this.edgePauseMs = 0,
    this.tags = const TagOptions(),
    this.exam = const ExamSettings(),
  });

  /// Đọc cột `settings_json`. Phần thiếu hoặc hỏng thì lấy mặc định, giá trị
  /// ngoài khoảng cho phép thì lấy mức gần nhất.
  factory LessonSettings.parse(String json) {
    Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      // Coi như chưa chỉnh gì.
    }
    const standard = LessonSettings();
    int read(String key, int fallback, int step, int min, int max) {
      final value = data is Map ? data[key] : null;
      if (value is! num || !value.isFinite) return fallback;
      return ((value / step).round() * step).clamp(min, max);
    }

    int pause(String key, int fallback, int max) =>
        read(key, fallback, pauseStepMs, 0, max);
    bool flag(String key, bool fallback) =>
        data is Map && data[key] is bool ? data[key] as bool : fallback;
    return LessonSettings(
      speed: read(_speed, standard.speed, speedStep, minSpeed, maxSpeed),
      sentencePauseMs: pause(
        _sentence,
        standard.sentencePauseMs,
        maxSentencePauseMs,
      ),
      turnPauseMs: pause(_turn, standard.turnPauseMs, maxTurnPauseMs),
      edgePauseMs: pause(_edge, standard.edgePauseMs, maxEdgePauseMs),
      tags: TagOptions(
        doubleLetters: flag(_doubleLetters, standard.tags.doubleLetters),
        doubleDigits: flag(_doubleDigits, standard.tags.doubleDigits),
        zeroAsOh: flag(_zeroAsOh, standard.tags.zeroAsOh),
      ),
      exam: ExamSettings.fromJson(data is Map ? data[_exam] : null),
    );
  }

  static const _speed = 'speedPercent';
  static const _sentence = 'sentencePauseMs';
  static const _turn = 'turnPauseMs';
  static const _edge = 'edgePauseMs';
  static const _doubleLetters = 'doubleLetters';
  static const _doubleDigits = 'doubleDigits';
  static const _zeroAsOh = 'zeroAsOh';
  static const _exam = 'exam';

  /// Tốc độ chung của bài.
  final int speed;
  final int sentencePauseMs;

  /// Giữa hai lượt thoại hoặc hai đoạn.
  final int turnPauseMs;

  /// Ở đầu bài và ở cuối bài, hai chỗ bằng nhau.
  final int edgePauseMs;

  /// Cách đọc `{spell:}` và `{digits:}`.
  final TagOptions tags;

  final ExamSettings exam;

  Pauses get pauses => Pauses(
    sentence: Duration(milliseconds: sentencePauseMs),
    turn: Duration(milliseconds: turnPauseMs),
    edge: Duration(milliseconds: edgePauseMs),
  );

  /// Tốc độ của nhân vật có độ lệch [offset], xem `Character.speedOffset`.
  int speedOf(int offset) => (speed + offset).clamp(slowest, fastest);

  /// Khoảng tốc độ mà một nhân vật được chọn.
  int get slowest => (speed - maxSpeedOffset).clamp(minSpeed, maxSpeed);
  int get fastest => (speed + maxSpeedOffset).clamp(minSpeed, maxSpeed);

  bool hasSamePauses(LessonSettings other) =>
      sentencePauseMs == other.sentencePauseMs &&
      turnPauseMs == other.turnPauseMs &&
      edgePauseMs == other.edgePauseMs;

  /// Bản chốt để tạo bài, xem [ExamSettings.resolve].
  LessonSettings resolve(int characterCount, {String? announcerId}) =>
      copyWith(exam: exam.resolve(characterCount, announcerId: announcerId));

  /// Mọi thứ không phải đọc lại đều giống nhau. Hai bên phải là bản chốt.
  bool hasSameLayout(LessonSettings other) =>
      hasSamePauses(other) && exam.hasSameParts(other.exam);

  /// Câu dẫn của [part] nghe giống hệt ở [other]. Hai bên phải là bản chốt.
  /// [reread] là các câu dẫn nghe khác đi vì từ điển phát âm đã đổi.
  bool announcesLike(
    LessonSettings other,
    LessonPart part, [
    Set<LessonPart> reread = const {},
  ]) {
    final text = exam.texts[part] ?? '';
    return !reread.contains(part) &&
        text == (other.exam.texts[part] ?? '') &&
        exam.voiceId == other.exam.voiceId &&
        speed == other.speed &&
        !readsDifferently(text, tags, other.tags);
  }

  /// Có câu dẫn phải đọc mới so với [rendered]. Hai bên phải là bản chốt;
  /// [reread] như ở [announcesLike].
  bool needsAnnouncing(
    LessonSettings rendered, [
    Set<LessonPart> reread = const {},
  ]) => announcedParts.any(
    (part) =>
        (exam.texts[part] ?? '').isNotEmpty &&
        !announcesLike(rendered, part, reread),
  );

  /// Các câu dẫn nghe khác đi vì từ điển phát âm đổi như [difference].
  Set<LessonPart> announcementsIn(DictionaryDifference difference) => {
    for (final part in announcedParts)
      if (difference.affects(exam.texts[part] ?? '')) part,
  };

  LessonSettings copyWith({
    int? speed,
    int? sentencePauseMs,
    int? turnPauseMs,
    int? edgePauseMs,
    TagOptions? tags,
    ExamSettings? exam,
  }) => LessonSettings(
    speed: speed ?? this.speed,
    sentencePauseMs: sentencePauseMs ?? this.sentencePauseMs,
    turnPauseMs: turnPauseMs ?? this.turnPauseMs,
    edgePauseMs: edgePauseMs ?? this.edgePauseMs,
    tags: tags ?? this.tags,
    exam: exam ?? this.exam,
  );

  String toJson() => jsonEncode({
    _speed: speed,
    _sentence: sentencePauseMs,
    _turn: turnPauseMs,
    _edge: edgePauseMs,
    _doubleLetters: tags.doubleLetters,
    _doubleDigits: tags.doubleDigits,
    _zeroAsOh: tags.zeroAsOh,
    if (exam != const ExamSettings()) _exam: exam,
  });

  @override
  bool operator ==(Object other) =>
      other is LessonSettings &&
      speed == other.speed &&
      tags == other.tags &&
      exam == other.exam &&
      hasSamePauses(other);

  @override
  int get hashCode =>
      Object.hash(speed, sentencePauseMs, turnPauseMs, edgePauseMs, tags, exam);
}

/// Nhịp đọc theo trình độ. Không đụng tới nghỉ đầu, cuối bài và tốc độ riêng
/// của nhân vật.
enum LessonPreset {
  a2(speed: 85, sentencePauseMs: 1000, turnPauseMs: 1500),
  b1(speed: 95, sentencePauseMs: 600, turnPauseMs: 1000),
  b2(speed: 100, sentencePauseMs: 300, turnPauseMs: 600);

  const LessonPreset({
    required this.speed,
    required this.sentencePauseMs,
    required this.turnPauseMs,
  });

  final int speed;
  final int sentencePauseMs;
  final int turnPauseMs;

  LessonSettings applyTo(LessonSettings settings) => settings.copyWith(
    speed: speed,
    sentencePauseMs: sentencePauseMs,
    turnPauseMs: turnPauseMs,
  );
}

/// Mọi thứ chỉnh được ở bảng cài đặt của một bài: nhịp đọc chung và độ lệch tốc
/// độ của từng nhân vật theo id.
class LessonTuning {
  LessonTuning(this.settings, [Map<int, int> speedOffsets = const {}])
    : speedOffsets = Map.unmodifiable(speedOffsets);

  final LessonSettings settings;
  final Map<int, int> speedOffsets;

  /// Tốc độ của một người đọc; [characterId] là null với đoạn văn.
  int speedOf(int? characterId) =>
      settings.speedOf(speedOffsets[characterId] ?? 0);

  LessonTuning withSettings(LessonSettings settings) =>
      LessonTuning(settings, speedOffsets);

  /// Chọn tốc độ [speed] cho riêng một nhân vật.
  LessonTuning withSpeed(int characterId, int speed) => LessonTuning(settings, {
    ...speedOffsets,
    characterId:
        speed.clamp(settings.slowest, settings.fastest) - settings.speed,
  });

  @override
  bool operator ==(Object other) =>
      other is LessonTuning &&
      other.settings == settings &&
      other.speedOffsets.length == speedOffsets.length &&
      speedOffsets.entries.every((e) => other.speedOffsets[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
    settings,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in speedOffsets.entries) (key, value),
    ]),
  );
}
