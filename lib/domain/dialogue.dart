import 'character.dart';

/// Lượt đang gõ dở ở thanh soạn, chưa thêm vào hội thoại. [speakerId] chỉ có
/// khi giáo viên tự chọn người nói; null là người kế tiếp theo vòng.
typedef TurnDraft = ({int? speakerId, String text});

const emptyTurnDraft = (speakerId: null, text: '');

/// Người nói sau nhân vật [lastId], theo vòng của [cast]. Chưa có lượt nào thì
/// là nhân vật đầu tiên.
Character nextSpeaker(List<Character> cast, int? lastId) =>
    cast[(cast.indexWhere((c) => c.id == lastId) + 1) % cast.length];

/// Bong bóng của [character] nằm bên phải. Theo màu chứ không theo vị trí, để
/// xoá người khác không làm đổi bên. Chỉ khi hai người còn lại cùng một bên thì
/// người có màu sau mới sang bên kia.
bool isOnRight(Character character, List<Character> cast) {
  final right = character.colorIndex.isOdd;
  final sameSide = cast.every((c) => c.colorIndex.isOdd == right);
  final isFirst = cast.every((c) => c.colorIndex >= character.colorIndex);
  return sameSide && !isFirst ? !right : right;
}
