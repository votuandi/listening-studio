import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/project_summary.dart';

void main() {
  test('đếm từ theo mọi loại khoảng trắng', () {
    expect(countWords(''), 0);
    expect(countWords(' \n '), 0);
    expect(countWords("It's 9:30."), 2);
    expect(countWords('  one  two\n\nthree\tfour\u00A0five '), 5);
    expect(countWords('chợ sáng'), 2);
  });

  test('ước tính 150 từ mỗi phút', () {
    expect(estimateDuration(0), Duration.zero);
    expect(estimateDuration(150), const Duration(minutes: 1));
    expect(estimateDuration(85), const Duration(seconds: 34));
  });
}
