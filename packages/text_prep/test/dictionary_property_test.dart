@Tags(['property'])
library;

import 'dart:math';

import 'package:test/test.dart';
import 'package:text_prep/src/dictionary.dart' show DictionaryPass;
import 'package:text_prep/text_prep.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

const _words = [
  'Nguyen', 'nguyen', 'Nguyễn', 'Hue', 'Ha', 'Long', 'Ha Long', 'IELTS', //
  'Mr.', 'the', 'A4', '5', 'Wi-Fi', "don't", 'Ha Long Bay', 'x',
];
const _pieces = [
  ..._words, ' ', ' ', ' ', ' ', ', ', '. ', "'s ", '-', '’', '? ', '5.5 ', //
  '{spell:Hue}',
  '{digits:55}',
  '{say:Ha|Long}',
  '[pause 1]',
  '[Hue',
  '\u0301',
  '£3 ',
];

void main() {
  test('chỉ câu có mục khớp mới đổi, cùng đầu vào thì cùng kết quả, chữ hiển '
      'thị không đổi', () {
    final random = Random(29);
    var changed = 0;
    for (var i = 0; i < 2000; i++) {
      final text = [
        for (var n = 1 + random.nextInt(20); n > 0; n--)
          _pieces[random.nextInt(_pieces.length)],
      ].join();
      final dictionary = ReadingDictionary([
        for (final (i, word) in _words.indexed)
          if (random.nextBool())
            (
              word: word,
              // Cách đọc chứa chính các từ gốc.
              reading: 'Q$i ${_words[random.nextInt(_words.length)]}',
              matchCase: random.nextBool(),
            ),
      ]);
      final used = dictionary.usedIn([text]);
      final difference = DictionaryDifference(
        dictionary,
        ReadingDictionary.empty,
      );
      for (final sentence in splitSentences(text)) {
        final plain = readSentence(sentence);
        final read = readSentence(sentence, dictionary: dictionary);
        String spoken(ScriptSentence s) =>
            [for (final p in s.parts) (p.before, p.text)].toString();
        final isSame = !difference.affects(sentence);
        if (isSame) {
          expect(spoken(read), spoken(plain), reason: sentence);
        } else {
          changed++;
          expect(spoken(read), isNot(spoken(plain)), reason: sentence);
        }
        expect(read.text, sentence);
        expect(read.display, plain.display);
        expect(read.pauseAfter, plain.pauseAfter);
        expect(read.parts.length, plain.parts.length, reason: sentence);
        expect(read.parts.isNotEmpty, isReadable(sentence), reason: sentence);
        expect(
          spoken(readSentence(sentence, dictionary: used)),
          spoken(read),
          reason: 'chỉ cần các mục đã dùng: $sentence',
        );
        expect(
          spoken(readSentence(unorm.nfd(sentence), dictionary: dictionary)),
          spoken(readSentence(unorm.nfc(sentence), dictionary: dictionary)),
        );
      }
    }
    expect(changed, greaterThan(1000));
  });

  test('phần ngoài chỗ khớp giữ nguyên từng ký tự', () {
    final random = Random(2912);
    const quotes = ["'", '’', 'ʼ', '‘', '＇'];
    final dictionary = ReadingDictionary([
      (word: 'OʼBrien', reading: 'Oh Brian', matchCase: false),
      (word: 'Hue', reading: 'Hway', matchCase: false),
    ]);
    for (var i = 0; i < 2000; i++) {
      final text = StringBuffer();
      final expected = StringBuffer();
      String quote() => quotes[random.nextInt(quotes.length)];
      for (var n = 1 + random.nextInt(8); n > 0; n--) {
        final isWord = random.nextBool();
        final (source, reading) = switch (random.nextInt(2)) {
          0 => ('O${quote()}Brien', 'Oh Brian'),
          _ => ('Hue', 'Hway'),
        };
        final other = [
          'D${quote()}Angelo',
          'O${quote()}Brie',
          'Hu${quote()}e',
          'Huế',
          '  ',
          '${quote()}${quote()}',
          'Hues',
        ][random.nextInt(7)];
        final after = [' ', '${quote()}s ', ', ', ' – '][random.nextInt(4)];
        text.write((isWord ? source : other) + after);
        expected.write((isWord ? reading : other) + after);
      }
      final pass = DictionaryPass(dictionary, '$text');
      expect(pass.reveal(pass.hide('$text')), '$expected', reason: '$text');
    }
  });
}
