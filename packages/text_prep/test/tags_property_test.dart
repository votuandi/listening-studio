@Tags(['property'])
library;

import 'dart:math';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

const _pieces = [
  'Hello', 'the', 'Mr.', '.', '. ', '?', ' ', ' ', ' ', '\n', '\n\n', '\r\n', //
  ',', 'Tom', 'a', '5', '£2.50', 'chợ', '😀', 'e\u0301', '漢',
  '[pause 2]', '[pause 0.5]', '[pause', '[pause ]', '[pause 99]', '[note]',
  '{spell:SMITH}', '{spell:', '{spell:O\'Neill}', '{spell:}', '{spell',
  '{digits:07700 900461}', '{digits:', '{digits:x}',
  '{say:read|red}', '{say:Dr. No.|Doctor No}', '{say:', '|', '{x}',
  '{', '}', '[', ']', '}}', ':', '{SPELL:Ab}',
];
final _almostTag = RegExp(r'(?:\[pause|\{spell)[\p{L}\p{N}]', unicode: true);
final _space = RegExp(r'\s+');
final _wordCharacters = RegExp(r'[^\p{L}\p{M}\p{N}\p{S}]', unicode: true);

final _validPieces = [
  for (final piece in _pieces)
    if (countTagProblems(piece) == 0 &&
            !RegExp(r'[{}\[\]|:]$').hasMatch(piece) ||
        parseTags(piece).any((tag) => tag.problem == null))
      piece,
];

String _random(Random random, int most, List<String> pieces) => [
  for (var n = random.nextInt(most); n > 0; n--)
    pieces[random.nextInt(pieces.length)],
].join();

void main() {
  test('3.000 văn bản: không ném lỗi, tag đúng vị trí, không mất chữ, '
      'câu không cắt đôi tag', () {
    final random = Random(27);
    var valid = 0;
    var broken = 0;
    for (var i = 0; i < 3000; i++) {
      final isValid = i.isEven;
      final text = _random(
        random,
        i % 10 < 2 ? 400 : 40,
        isValid ? _validPieces : _pieces,
      );
      final tags = parseTags(text);
      if (isValid) expect(countTagProblems(text), 0, reason: text);
      var end = 0;
      final outside = StringBuffer();
      for (final tag in tags) {
        expect(tag.start, greaterThanOrEqualTo(end), reason: text);
        expect(tag.end, inInclusiveRange(tag.start + 1, text.length));
        final source = text.substring(tag.start, tag.end);
        expect(source, startsWith(tag.kind == TagKind.pause ? '[' : '{'));
        expect(source, isNot(contains('\n')));
        expect(source.toLowerCase(), contains(tag.kind.name));
        outside.write(text.substring(end, tag.start));
        if (tag.problem == null) {
          valid++;
          expect(source, endsWith(tag.kind == TagKind.pause ? ']' : '}'));
          outside.write(tag.display);
        } else {
          broken++;
          outside.write(source);
        }
        end = tag.end;
      }
      outside.write(text.substring(end));
      // Bản dễ đọc giữ mọi chữ ngoài tag, đúng thứ tự.
      expect(
        transcriptText(text).replaceAll(_wordCharacters, ''),
        '$outside'.replaceAll(_wordCharacters, ''),
      );

      final sentences = [
        for (final p in splitParagraphs(text)) ...splitSentences(p),
      ];
      expect(
        sentences.join().replaceAll(_space, ''),
        text.replaceAll(_space, ''),
      );
      // Tag sai dài cả trăm chữ có thể bị cắt; bài có tag sai không được đọc.
      if (isValid) {
        expect(
          [
            for (final sentence in sentences)
              for (final tag in parseTags(sentence))
                sentence.substring(tag.start, tag.end),
          ],
          [for (final tag in tags) text.substring(tag.start, tag.end)],
          reason: text,
        );
      }
      for (final sentence in sentences) {
        expect(sentence.length, lessThanOrEqualTo(maxSentenceLength));
        final read = readSentence(sentence);
        expect(read.text, sentence);
        expect(read.display, transcriptText(sentence).trim());
        for (final (j, part) in read.parts.indexed) {
          expect(part.text.trim(), isNotEmpty);
          if (j > 0) expect(part.before, greaterThan(Duration.zero));
          // "{spellTom" không mở đầu bằng tên tag nên là chữ thường.
          if (parseTags(sentence).every((t) => t.problem == null) &&
              !_almostTag.hasMatch(sentence)) {
            expect(
              part.text.toLowerCase(),
              isNot(contains(RegExp(r'spell|digits|pause|[{\[]say'))),
              reason: sentence,
            );
          }
        }
        // Tổng thời gian nghỉ của tag không mất.
        final pauses = parseTags(sentence)
            .fold(Duration.zero, (sum, tag) => sum + tag.pause);
        final silence = read.parts.fold(
          read.pauseAfter,
          (sum, part) => sum + part.before,
        );
        expect(silence, greaterThanOrEqualTo(pauses));
      }
    }
    expect(valid, greaterThan(3000));
    expect(broken, greaterThan(3000));
  });

  test('gõ dần từng ký tự của một câu có tag không bao giờ ném lỗi', () {
    const text =
        'My name is {spell:WALLACE}[pause 1.5] {say:a|b} {digits:07 7}.';
    for (var i = 0; i <= text.length; i++) {
      for (final part in [text.substring(0, i), text.substring(i)]) {
        parseTags(part);
        transcriptText(part);
        splitSentences(part).forEach(readSentence);
      }
    }
  });
}
