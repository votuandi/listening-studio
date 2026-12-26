import 'package:text_prep/text_prep.dart' show Accent;

import 'lesson_settings.dart';

export 'package:text_prep/text_prep.dart' show Accent;

enum ProjectType { passage, dialogue }

/// Vùng giọng giáo viên chọn cho cả bài. Lưu theo tên, nên không đổi tên.
enum ProjectAccent {
  us(Accent.us),
  uk(Accent.uk),

  /// Trộn giọng Mỹ và Anh.
  mixed(null);

  const ProjectAccent(this.only);

  /// Vùng duy nhất của bài, null khi trộn.
  final Accent? only;
}

/// Một bài nghe.
class Project {
  const Project({
    required this.id,
    required this.title,
    required this.type,
    required this.accent,
    this.voiceId,
    required this.settingsJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final ProjectType type;
  final ProjectAccent accent;

  /// Giọng đã gán cho người đọc của đoạn văn; null khi chưa gán. Hội thoại gán
  /// giọng cho từng nhân vật.
  final String? voiceId;

  /// Tuỳ chỉnh bài nghe dạng JSON, đọc qua [settings].
  final String settingsJson;
  LessonSettings get settings => LessonSettings.parse(settingsJson);
  final DateTime createdAt;
  final DateTime updatedAt;

  Project copyWith({
    String? title,
    ProjectAccent? accent,
    String? settingsJson,
  }) => Project(
    id: id,
    title: title ?? this.title,
    type: type,
    accent: accent ?? this.accent,
    voiceId: voiceId,
    settingsJson: settingsJson ?? this.settingsJson,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  Object get _fields =>
      (id, title, type, accent, voiceId, settingsJson, createdAt, updatedAt);

  @override
  bool operator ==(Object other) =>
      other is Project && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;
}
