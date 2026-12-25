/// Một nhân vật trong hội thoại.
class Character {
  const Character({
    required this.id,
    required this.projectId,
    required this.name,
    required this.voiceId,
    required this.order,
  });

  final int id;
  final int projectId;
  final String name;

  /// Null khi chưa gán giọng.
  final String? voiceId;
  final int order;

  /// [voiceId] là hàm để phân biệt "giữ nguyên" với "bỏ giọng" (`() => null`).
  Character copyWith({String? name, String? Function()? voiceId, int? order}) =>
      Character(
        id: id,
        projectId: projectId,
        name: name ?? this.name,
        voiceId: voiceId == null ? this.voiceId : voiceId(),
        order: order ?? this.order,
      );

  Object get _fields => (id, projectId, name, voiceId, order);

  @override
  bool operator ==(Object other) =>
      other is Character && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;
}
