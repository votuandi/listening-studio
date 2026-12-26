import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/character.dart';

void main() {
  test('tên trống, quá dài', () {
    expect(checkCharacterName(' \t', const []), CharacterProblem.emptyName);
    expect(checkCharacterName('x' * 30, const []), isNull);
    expect(checkCharacterName(' ${'x' * 30} ', const []), isNull);
    expect(
      checkCharacterName('x' * 31, const []),
      CharacterProblem.nameTooLong,
    );
    // Chữ có dấu rời là hai mã Unicode nhưng một ký tự.
    expect(checkCharacterName('e\u0301' * 30, const []), isNull);
  });

  test('trùng tên không phân biệt hoa thường, khoảng trắng, cách gõ dấu', () {
    const others = ['Receptionist', 'Cô Hoà'];
    for (final name in ['receptionist', ' RECEPTIONIST ', 'CÔ  HOÀ']) {
      expect(
        checkCharacterName(name, others),
        CharacterProblem.duplicateName,
        reason: name,
      );
    }
    expect(
      checkCharacterName('Co\u0302 Hoa\u0300', others),
      CharacterProblem.duplicateName,
    );
    expect(checkCharacterName('Cô Hoa', others), isNull);
    expect(checkCharacterName('Receptionist 2', others), isNull);
  });
}
