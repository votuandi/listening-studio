import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/vietnamese_text.dart';

void main() {
  test('bỏ khác biệt hoa thường, giữ dấu', () {
    expect(foldVietnamese('BÀI NGHE Số 5'), 'bài nghe số 5');
    expect(foldVietnamese('ĐỒNG HỒ'), 'đồng hồ');
    expect(foldVietnamese('Bai'), isNot(foldVietnamese('Bài')));
  });

  test('dấu rời ghép thành chữ dựng sẵn, dấu nào đứng trước cũng được', () {
    for (final (loose, expected) in [
      ('Ba\u0300i', 'bài'),
      ('vie\u0323\u0302t', 'việt'), // thứ tự NFD
      ('vie\u0302\u0323t', 'việt'),
      ('vi\u1EB9\u0302t', 'việt'),
      ('vi\u00EA\u0323t', 'việt'),
      ('u\u031Bo\u031B\u0301c', 'ước'),
      ('a\u0306\u0301', 'ắ'),
    ]) {
      expect(foldVietnamese(loose), expected);
    }
    // Dấu không thuộc tiếng Việt thì để nguyên.
    expect(foldVietnamese('n\u0303\u0300'), 'n\u0303\u0300');
    expect(foldVietnamese('\u0300a'), '\u0300a');
    expect(foldVietnamese(''), '');
  });

  test('xếp theo bảng chữ cái tiếng Việt', () {
    const sorted = [
      '10 câu',
      'an',
      'Ăn',
      'ân',
      'ba',
      'bà',
      'bá',
      'Bạ',
      'bà con',
      'dê',
      'Đa',
      'em',
      'êm',
      'Unit 5',
      'unit 5 – Hotel',
      'ưa',
      'zoo',
    ];
    expect([...sorted.reversed]..sort(compareVietnamese), sorted);
    expect(compareVietnamese('Hotel', 'hotel'), 0);
  });

  test('số xếp theo giá trị', () {
    const sorted = [
      '2 câu',
      '10 câu',
      'Bài nghe 14/12 – 1',
      'Bài nghe 14/12 – 2',
      'Bài nghe 14/12 – 10',
      'Unit 0',
      'Unit 05 – Hotel',
      'Unit 5 – Market',
      'Unit 12',
      'Unit 99999999999999999999',
      'Unit 100000000000000000000',
      'Unit A',
    ];
    expect([...sorted.reversed]..sort(compareVietnamese), sorted);
  });
}
