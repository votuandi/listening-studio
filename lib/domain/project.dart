import 'package:text_prep/text_prep.dart' show Accent;

export 'package:text_prep/text_prep.dart' show Accent;

enum ProjectType { passage, dialogue }

/// Một bài nghe.
class Project {
  const Project({
    required this.id,
    required this.title,
    required this.type,
    required this.accent,
    required this.settingsJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String title;
  final ProjectType type;
  final Accent accent;

  /// Tuỳ chỉnh bài nghe (tốc độ, khoảng nghỉ, số lần phát) dạng JSON.
  final String settingsJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Project copyWith({String? title, Accent? accent, String? settingsJson}) =>
      Project(
        id: id,
        title: title ?? this.title,
        type: type,
        accent: accent ?? this.accent,
        settingsJson: settingsJson ?? this.settingsJson,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  Object get _fields =>
      (id, title, type, accent, settingsJson, createdAt, updatedAt);

  @override
  bool operator ==(Object other) =>
      other is Project && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;
}
