@Tags(['vectors'])
library;

import 'dart:convert';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

import 'support/fixtures.dart';

ReadingRule _rule(String word, String reading, {bool matchCase = false}) =>
    (word: word, reading: reading, matchCase: matchCase);

Future<void> main() async {
  final file = await repoFile('test/fixtures/text_prep/dictionary.json');
  final vectors = (jsonDecode(file.readAsStringSync()) as List<Object?>)
      .cast<Map<String, Object?>>();

  for (final vector in vectors) {
    final input = vector['input']! as String;
    test(jsonEncode([input, vector['dictionary']]), () {
      final dictionary = ReadingDictionary([
        for (final rule
            in (vector['dictionary']! as List<Object?>)
                .cast<Map<String, Object?>>())
          _rule(
            rule['word']! as String,
            rule['reading']! as String,
            matchCase: rule['matchCase'] as bool? ?? false,
          ),
      ]);
      final read = readSentence(input, dictionary: dictionary);
      expect(
        [for (final part in read.parts) part.text],
        vector['parts'],
        reason: vector['note'] as String?,
      );
      expect(read.text, input);
      expect(read.display, readSentence(input).display);
    });
  }

  final nguyen = ReadingDictionary([_rule('Nguyen', 'Win')]);

  test(
    'từ trong cách đọc không bị báo là từ lạ, từ khác thì vẫn báo',
    () async {
      final g2p = await loadG2p();
      final read = readSentence(
        "Hue's IELTS zorbix",
        dictionary: ReadingDictionary([
          _rule('Hue', 'Hwayp'),
          _rule('IELTS', 'eye-elts'),
        ]),
      );
      final spoken = g2p.sentence(read.parts.single.text, Accent.us);
      expect(spoken.unknown, ["Hwayp's", 'elts', 'zorbix']);
      expect(read.withoutKnown(spoken.unknown), ['zorbix']);
      expect(readSentence('Hway').withoutKnown(['Hway']), ['Hway']);
      expect(
        readSentence(
          'Hue',
          dictionary: ReadingDictionary([_rule('Hue', 'Huế 河内')]),
        ).withoutKnown(['Huế', '河内']),
        ['河内'],
        reason: 'model bỏ qua chữ này, không phải đoán',
      );
    },
  );

  test('câu đọc khác đi giữa hai từ điển', () {
    const text = 'Hi Nguyen. Hello. Nguyen and Nguyen! {spell:Nguyen}';
    List<String> changed(
      ReadingDictionary a,
      ReadingDictionary b, [
      String of = text,
    ]) {
      final difference = DictionaryDifference(a, b);
      final sentences = splitSentences(of).where(difference.affects).toList();
      expect(difference.affects(of), sentences.isNotEmpty);
      return sentences;
    }

    const both = ['Hi Nguyen.', 'Nguyen and Nguyen!'];
    expect(changed(nguyen, ReadingDictionary.empty), both);
    expect(changed(ReadingDictionary.empty, nguyen), both);
    expect(
      changed(nguyen, ReadingDictionary([_rule('nguyen', 'Win')])),
      isEmpty,
      reason: 'cùng cách đọc',
    );
    expect(
      changed(
        nguyen,
        ReadingDictionary([_rule('nguyen', 'Win', matchCase: true)]),
      ),
      both,
    );
    expect(
      changed(
        nguyen,
        ReadingDictionary([_rule('Nguyen', 'Win'), _rule('Nguyen Van', 'X')]),
        'Nguyen Van Binh. Nguyen.',
      ),
      ['Nguyen Van Binh.'],
      reason: 'mục dài hơn thắng',
    );
  });

  test('phần từ điển mà một bài dùng', () {
    final dictionary = ReadingDictionary([
      _rule('Ha', 'Hah'),
      _rule('Ha Long', 'Ha Long Bay'),
      _rule('Hue', 'Hway'),
    ]);
    List<String> used(String text) => [
      for (final rule in dictionary.usedIn([text]).rules) rule.word,
    ];
    expect(used('Ha Long.'), ['Ha Long']);
    expect(used('Ha Noi. {spell:Hue}'), ['Ha']);
    expect(used('Hello.'), isEmpty);
  });

  test('hai mục trùng nhau', () {
    ReadingRule rule(String word, {bool matchCase = false}) =>
        _rule(word, 'x', matchCase: matchCase);
    expect(sameWord(rule('Nguyễn'), rule('  nguye\u0302\u0303n ')), isTrue);
    expect(sameWord(rule("O'Hara"), rule('O’HARA')), isTrue);
    expect(sameWord(rule('Ha  Long'), rule('ha long')), isTrue);
    expect(sameWord(rule('Nguyen'), rule('Nguyễn')), isFalse);
    expect(sameWord(rule('US', matchCase: true), rule('us')), isTrue);
    expect(
      sameWord(rule('US', matchCase: true), rule('us', matchCase: true)),
      isFalse,
    );
  });

  test('từ và cách đọc hợp lệ', () {
    for (final text in ['Nguyen', '5G', 'eye-elts', 'C++', 'Huế']) {
      expect(isDictionaryText(text), isTrue, reason: text);
    }
    for (final text in ['', '  ', '?!', '-', '{say:a|b}', 'Win [pause 3]']) {
      expect(isDictionaryText(text), isFalse, reason: text);
    }
  });

  test('chạy tuyến tính với chữ dán bừa và bài dài', () {
    final dictionary = ReadingDictionary([
      for (var i = 0; i < 1000; i++) _rule('word$i name', 'x$i'),
      _rule('Ha Long', 'Bay'),
    ]);
    for (final text in [
      ' ' * 5000,
      "'" * 5000,
      'a' * 5000,
      'Ha ' * 5000,
      "a'" * 5000,
      '5,' * 5000,
      List.filled(2500, 'word7 name Ha Long.').join(' '),
    ]) {
      final watch = Stopwatch()..start();
      dictionary.usedIn([text]);
      DictionaryDifference(dictionary, nguyen).affects(text);
      expect(watch.elapsedMilliseconds, lessThan(500));
    }
  });

  test('mọi kiểu dấu nháy là một, và chỉ thay đúng tên', () {
    const quotes = ["'", '’', 'ʼ', '‘', '＇'];
    String read(String text, String word) => readSentence(
      text,
      dictionary: ReadingDictionary([_rule(word, 'Oh Brian')]),
    ).parts.single.text;
    for (final inWord in quotes) {
      for (final q in quotes) {
        final word = 'O${inWord}Brien';
        expect(read('O${q}Brien went home.', word), 'Oh Brian went home.');
        // Phần không khớp giữ như bước chuẩn hoá vẫn đọc: nó không đổi "＇".
        final after = q == '＇' ? q : "'";
        expect(read('O${q}Brien${q}s car.', word), 'Oh Brian${after}s car.');
        expect(read('D${q}Angelo went.', word), 'D${after}Angelo went.');
        expect(read('Nguyen${q}s car.', 'Nguyen'), 'Oh Brian${after}s car.');
      }
      expect(dictionaryKey('O${inWord}Brien'), "o'brien");
      expect(isDictionaryText(inWord), isFalse);
    }
  });

  test('mục đọc ra y như bước chuẩn hoá vẫn đọc thì không đổi gì', () {
    final difference = DictionaryDifference(
      ReadingDictionary.empty,
      ReadingDictionary([_rule('Mr.', 'Mister')]),
    );
    expect(difference.affects('Meet Mr. Smith.'), isFalse);
    expect(difference.affects('Mr. {spell:Smith} [pause 1] ok'), isFalse);
    final other = DictionaryDifference(
      ReadingDictionary.empty,
      ReadingDictionary([_rule('Mr.', 'Mista')]),
    );
    expect(other.affects('Hi. Meet Mr. Smith.'), isTrue);
  });
}
