import 'package:audio_mix/audio_mix.dart' show LessonPart;

import 'spoken_seconds.dart' as seconds;

const minPlays = 1;
const maxPlays = 3;
const maxQuestionSeconds = 120;
const questionSecondsStep = 5;

/// Các phần có câu dẫn, đúng thứ tự nghe.
const announcedParts = [
  LessonPart.intro,
  LessonPart.question,
  LessonPart.again,
];

/// Cấu trúc bài thi: beep, câu giới thiệu, thời gian đọc câu hỏi, số lần phát.
/// Mặc định là tắt, để bài có từ trước không đổi.
class ExamSettings {
  const ExamSettings({
    this.enabled = false,
    this.plays = 2,
    this.questionSeconds = 30,
    this.beep = true,
    this.texts = const {},
    this.voiceId,
  });

  /// Phần thiếu hoặc hỏng thì lấy mặc định.
  factory ExamSettings.fromJson(Object? json) {
    if (json is! Map) return const ExamSettings();
    const standard = ExamSettings();
    int number(String key, int fallback, int step, int min, int max) =>
        switch (json[key]) {
          final num value when value.isFinite =>
            ((value / step).round() * step).clamp(min, max),
          _ => fallback,
        };
    bool flag(String key, bool fallback) => switch (json[key]) {
      final bool value => value,
      _ => fallback,
    };
    final texts = json[_texts];
    return ExamSettings(
      enabled: flag(_enabled, standard.enabled),
      plays: number(_plays, standard.plays, 1, minPlays, maxPlays),
      questionSeconds: number(
        _questionSeconds,
        standard.questionSeconds,
        questionSecondsStep,
        0,
        maxQuestionSeconds,
      ),
      beep: flag(_beep, standard.beep),
      texts: {
        if (texts is Map)
          for (final part in announcedParts)
            if (texts[part.name] case final String text) part: text,
      },
      voiceId: switch (json[_voiceId]) {
        final String id => id,
        _ => null,
      },
    );
  }

  static const _enabled = 'enabled';
  static const _plays = 'plays';
  static const _questionSeconds = 'questionSeconds';
  static const _beep = 'beep';
  static const _texts = 'texts';
  static const _voiceId = 'voiceId';

  final bool enabled;

  /// Số lần phát nội dung bài.
  final int plays;

  /// Im lặng để đọc câu hỏi. 0 là không có phần này, kể cả câu báo trước nó.
  final int questionSeconds;

  /// Beep ở đầu và cuối bài.
  final bool beep;

  /// Câu dẫn giáo viên đã sửa. Không có thì dùng câu mẫu, để trống thì bỏ câu
  /// đó.
  final Map<LessonPart, String> texts;

  /// Giọng người dẫn giáo viên đã chọn; null thì app chọn.
  final String? voiceId;

  /// Giọng giáo viên đã chọn, khi còn câu dẫn để đọc: chỉ lúc đó mới giữ chỗ.
  String? get reservedVoiceId => announcements(0).isEmpty ? null : voiceId;

  /// Câu báo giáo viên tự viết có nhắc tới thời gian mà không chắc là đúng
  /// [questionSeconds].
  bool get hasUnclearSeconds =>
      _has(LessonPart.question) &&
      seconds.hasUnclearSeconds(
        texts[LessonPart.question] ?? '',
        questionSeconds,
      );

  int get playCount => enabled ? plays : 1;
  int get questionTime => enabled ? questionSeconds : 0;
  bool get hasBeep => enabled && beep;

  /// Câu mẫu theo cài đặt hiện tại. [characterCount] là số nhân vật của hội
  /// thoại, 0 với đoạn văn.
  String template(LessonPart part, int characterCount) => switch (part) {
    LessonPart.intro => switch (characterCount) {
      0 => 'You will hear a talk.',
      1 => 'You will hear one person talking.',
      2 => 'You will hear a conversation between two people.',
      3 => 'You will hear a conversation between three people.',
      _ => 'You will hear a conversation between four people.',
    },
    LessonPart.question =>
      'You now have $questionSeconds seconds to look at the questions.',
    LessonPart.again => 'Now listen again.',
    LessonPart.beep || LessonPart.questionTime || LessonPart.body => '',
  };

  /// Các câu dẫn sẽ được đọc, đúng thứ tự nghe lần đầu.
  Map<LessonPart, String> announcements(int characterCount) => {
    for (final part in announcedParts)
      if (_has(part))
        if (texts[part] ?? template(part, characterCount) case final text
            when text.trim().isNotEmpty)
          part: text,
  };

  bool _has(LessonPart part) =>
      enabled &&
      switch (part) {
        LessonPart.question => questionSeconds > 0,
        LessonPart.again => plays > 1,
        _ => true,
      };

  /// Bản chốt để tạo bài và để so hai lần tạo: mọi câu dẫn đã thành chữ cụ thể,
  /// giọng là giọng thật sự đọc. Hai bản chốt bằng nhau thì nghe giống nhau.
  ExamSettings resolve(int characterCount, {String? announcerId}) {
    final spoken = announcements(characterCount);
    if (playCount == 1 && questionTime == 0 && !hasBeep && spoken.isEmpty) {
      return const ExamSettings();
    }
    return ExamSettings(
      enabled: true,
      plays: plays,
      questionSeconds: questionSeconds,
      beep: beep,
      texts: {for (final part in announcedParts) part: spoken[part] ?? ''},
      voiceId: spoken.isEmpty ? null : announcerId,
    );
  }

  /// Đổi [questionSeconds] thì số giây trong câu báo đã sửa đổi theo khi làm được,
  /// xem [seconds.replaceSeconds]. Câu mẫu thì luôn đúng.
  ExamSettings copyWith({
    bool? enabled,
    int? plays,
    int? questionSeconds,
    bool? beep,
    String? voiceId,
  }) => ExamSettings(
    enabled: enabled ?? this.enabled,
    plays: plays ?? this.plays,
    questionSeconds: questionSeconds ?? this.questionSeconds,
    beep: beep ?? this.beep,
    texts: switch (texts[LessonPart.question]) {
      final text? when questionSeconds != null => {
        ...texts,
        LessonPart.question: seconds.replaceSeconds(
          text,
          this.questionSeconds,
          questionSeconds,
        ),
      },
      _ => texts,
    },
    voiceId: voiceId ?? this.voiceId,
  );

  /// Sửa một câu dẫn; [text] là null thì về câu mẫu.
  ExamSettings withText(LessonPart part, String? text) => ExamSettings(
    enabled: enabled,
    plays: plays,
    questionSeconds: questionSeconds,
    beep: beep,
    texts: {...texts, part: ?text}
      ..removeWhere((p, _) => p == part && text == null),
    voiceId: voiceId,
  );

  Map<String, Object?> toJson() => {
    _enabled: enabled,
    _plays: plays,
    _questionSeconds: questionSeconds,
    _beep: beep,
    _texts: {
      for (final MapEntry(:key, :value) in texts.entries) key.name: value,
    },
    _voiceId: voiceId,
  };

  /// Như nhau trừ giọng người dẫn.
  bool hasSameParts(ExamSettings other) =>
      enabled == other.enabled &&
      plays == other.plays &&
      questionSeconds == other.questionSeconds &&
      beep == other.beep &&
      announcedParts.every((part) => texts[part] == other.texts[part]);

  @override
  bool operator ==(Object other) =>
      other is ExamSettings && hasSameParts(other) && voiceId == other.voiceId;

  @override
  int get hashCode => Object.hash(
    enabled,
    plays,
    questionSeconds,
    beep,
    voiceId,
    Object.hashAll([for (final part in announcedParts) texts[part]]),
  );
}
