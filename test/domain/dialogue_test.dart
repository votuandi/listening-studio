import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/dialogue.dart';

/// Các nhân vật có màu [colors], id là 10 + màu.
List<Character> _cast(List<int> colors) => [
  for (final (i, color) in colors.indexed)
    Character(
      id: 10 + color,
      projectId: 1,
      name: '$color',
      voiceId: null,
      order: i,
      colorIndex: color,
    ),
];

void main() {
  test('người kế tiếp theo vòng', () {
    final cast = _cast([0, 1, 2]);
    expect(nextSpeaker(cast, null).id, 10);
    expect(nextSpeaker(cast, 10).id, 11);
    expect(nextSpeaker(cast, 11).id, 12);
    expect(nextSpeaker(cast, 12).id, 10);
    expect(nextSpeaker(cast, 99).id, 10);
  });

  test('bên của bong bóng: xen kẽ, giữ nguyên khi xoá người khác, hai người '
      'còn lại luôn khác bên', () {
    String sides(List<int> colors) {
      final cast = _cast(colors);
      return [for (final c in cast) isOnRight(c, cast) ? 'P' : 'T'].join();
    }

    expect(sides([0, 1]), 'TP');
    expect(sides([0, 1, 2, 3]), 'TPTP');
    expect(sides([1, 2, 3]), 'PTP');
    expect(sides([1, 2]), 'PT');
    expect(sides([0, 3]), 'TP');
    expect(sides([0, 2]), 'TP');
    expect(sides([1, 3]), 'PT');
  });
}
