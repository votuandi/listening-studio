import 'package:characters/characters.dart';

import 'vietnamese_text.dart';

/// Mỗi hội thoại có từ 2 đến 4 nhân vật.
const minCharacters = 2;
const maxCharacters = 4;
const maxCharacterNameLength = 30;

enum CharacterProblem {
  emptyName,
  nameTooLong,

  /// Trùng với nhân vật khác của bài, không phân biệt hoa thường.
  duplicateName,

  /// Bài đã đủ [maxCharacters] nhân vật.
  tooMany,

  /// Xoá thì bài còn ít hơn [minCharacters] nhân vật.
  tooFew,
}

/// Việc bị từ chối vì trái quy tắc nhân vật. Không chứa tên nhân vật để có lỡ
/// ghi log cũng không lộ nội dung bài.
class CharacterException implements Exception {
  const CharacterException(this.problem);

  final CharacterProblem problem;

  @override
  String toString() => 'CharacterException(${problem.name})';
}

/// Tên như sẽ được lưu: bỏ khoảng trắng hai đầu, gộp khoảng trắng liền nhau.
String cleanCharacterName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Hai tên có cùng khoá là một nhân vật: không phân biệt hoa thường và khoảng
/// trắng thừa.
String characterNameKey(String name) =>
    foldVietnamese(cleanCharacterName(name));

/// Lỗi của [name] khi các nhân vật khác trong bài tên là [others]; null khi
/// dùng được. Đếm theo ký tự người dùng thấy, không theo mã Unicode.
CharacterProblem? checkCharacterName(String name, Iterable<String> others) {
  final clean = cleanCharacterName(name);
  if (clean.isEmpty) return CharacterProblem.emptyName;
  if (clean.characters.length > maxCharacterNameLength) {
    return CharacterProblem.nameTooLong;
  }
  return others.map(characterNameKey).contains(characterNameKey(clean))
      ? CharacterProblem.duplicateName
      : null;
}

/// Một nhân vật trong hội thoại.
class Character {
  const Character({
    required this.id,
    required this.projectId,
    required this.name,
    required this.voiceId,
    required this.order,
    required this.colorIndex,
    this.speedOffset = 0,
  });

  final int id;
  final int projectId;
  final String name;

  /// Null khi chưa gán giọng.
  final String? voiceId;
  final int order;

  /// Vị trí trong `CharacterColors`. Giữ nguyên khi nhân vật khác bị xoá, nên
  /// chip, bong bóng thoại và trình phát đều lấy màu từ đây, không theo [order].
  final int colorIndex;

  /// Tốc độ đọc riêng, lệch bao nhiêu phần trăm so với tốc độ chung của bài. Lưu
  /// độ lệch chứ không lưu tốc độ, nên đổi tốc độ chung thì người nói chậm vẫn
  /// chậm hơn, và không bao giờ lệch quá mức cho phép.
  final int speedOffset;

  /// [voiceId] là hàm để phân biệt "giữ nguyên" với "bỏ giọng" (`() => null`).
  Character copyWith({String? name, String? Function()? voiceId, int? order}) =>
      Character(
        id: id,
        projectId: projectId,
        name: name ?? this.name,
        voiceId: voiceId == null ? this.voiceId : voiceId(),
        order: order ?? this.order,
        colorIndex: colorIndex,
        speedOffset: speedOffset,
      );

  Object get _fields =>
      (id, projectId, name, voiceId, order, colorIndex, speedOffset);

  @override
  bool operator ==(Object other) =>
      other is Character && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;
}
