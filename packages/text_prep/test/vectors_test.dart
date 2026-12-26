@Tags(['vectors'])
library;

import 'dart:convert';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

import 'support/fixtures.dart';

Future<void> main() async {
  final vectors = await loadVectors();
  final g2p = await loadG2p();

  test('có ít nhất 150 câu', () {
    expect({
      for (final vector in vectors) ...vector.sentences,
    }, hasLength(greaterThanOrEqualTo(150)));
  });

  for (final (:input, :sentences, :spoken, :unknown, :note) in vectors) {
    test(jsonEncode(input), () {
      expect(
        [for (final p in splitParagraphs(input)) ...splitSentences(p)],
        sentences,
        reason: note,
      );
      expect(sentences.map(explain), spoken, reason: note);
      for (final accent in Accent.values) {
        expect([
          for (final sentence in spoken)
            ...g2p.sentence(sentence, accent).unknown,
        ], unknown);
      }
    });
  }
}
