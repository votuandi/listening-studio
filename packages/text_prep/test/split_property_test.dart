@Tags(['property'])
library;

import 'dart:math';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

const _pieces = [
  'Hello', 'the', 'Mr.', 'a.m.', 'e.g.', 'No.', '5', '3.5', '£2.50', '...', //
  '…', '.', '?', '!', '“', '”', '"', '(', ')', ',', 'I', 'J.', '1999.', '***',
  'chợ', 'Đồng', '😀', '[pause 2]', '\r\n', '\n', '\n\n', '\u00A0', ' ', ' ',
  ' ', ' ', '\t',
];

final _space = RegExp(r'\s+');

void main() {
  test('ghép lại đúng văn bản, không mất, không lặp', () {
    final random = Random(12);
    for (var i = 0; i < 2000; i++) {
      final text = [
        for (var n = random.nextInt(60); n > 0; n--)
          _pieces[random.nextInt(_pieces.length)],
      ].join();

      final paragraphs = splitParagraphs(text);
      expect(paragraphs.join(), text);
      final sentences = [for (final p in paragraphs) ...splitSentences(p)];
      expect(
        sentences.join().replaceAll(_space, ''),
        text.replaceAll(_space, ''),
      );
      for (final sentence in sentences) {
        expect(sentence, isNotEmpty);
        expect(sentence, sentence.trim());
        expect(text, contains(sentence));
      }
    }
  });
}
