import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/domain/dictionary_index.dart';

void main() {
  test('xếp theo bảng chữ cái Việt, tìm cả hai cột, tra mục trùng', () {
    final index = DictionaryIndex([
      (word: 'Unit 10', reading: 'ten', matchCase: false),
      (word: 'Đà', reading: 'da', matchCase: false),
      (word: 'Unit 2', reading: 'two', matchCase: false),
      (word: 'US', reading: 'U S', matchCase: true),
    ]);
    List<String> words(String query) => [
      for (final rule in index.find(query)) rule.word,
    ];
    expect(words(''), ['Đà', 'Unit 2', 'Unit 10', 'US']);
    expect(words(' T'), ['Unit 2', 'Unit 10']);
    expect(words('ĐÀ'), ['Đà']);
    expect(identical(index.find(''), index.rules), isTrue);
    bool has(String word, {bool matchCase = false}) => index.sameAs((
      word: word,
      reading: '',
      matchCase: matchCase,
    )).isNotEmpty;
    expect(has('us'), isTrue);
    expect(has('us', matchCase: true), isFalse);
    expect(has('x'), isFalse);
  });

  test('5.000 tên: xếp một lần nhanh, gõ một phím chỉ vài mili giây', () {
    final rules = [
      for (var i = 5000; i > 0; i--)
        (word: 'Nguyễn Văn $i', reading: 'Nwen $i', matchCase: false),
    ];
    final index = DictionaryIndex(rules);
    expect(index.rules, rules.reversed);
    final watch = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      expect(index.find('nguyễn văn 4999'), hasLength(1));
    }
    // Rộng gấp nhiều lần để không chập chờn; bản xếp lại mỗi lần mất cả giây.
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });
}
