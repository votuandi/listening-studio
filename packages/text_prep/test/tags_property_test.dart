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
        expect(
          transcriptText(sentence).length,
          lessThanOrEqualTo(maxSentenceLength),
        );
        final read = readSentence(sentence);
        expect(read.text, sentence);
        final outline = outlineSentence(sentence);
        expect(
          [for (final part in outline.parts) part.before],
          [for (final part in read.parts) part.before],
          reason: sentence,
        );
        expect(outline.pauseAfter, read.pauseAfter);
        expect(isReadable(sentence), read.parts.isNotEmpty, reason: sentence);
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

  List<List<String>> spokenParts(String text) => [
    for (final paragraph in splitParagraphs(text))
      for (final sentence in splitSentences(paragraph))
        if (readSentence(sentence) case final read when !read.isPause)
          [read.display, for (final part in read.parts) part.text],
  ];

  test('đổi số giây hay cách viết cú pháp không đổi câu và phần đọc', () {
    final random = Random(272);
    const words = [
      'cat ', 'Go ', 'yes, ', 'fine. ', 'We met Dr. Lee. ', 'a', '1,000 ', //
      'at 7:45 ', 'tea; ', '\n', '\n\n', 'extraordinarily ', 'chợ ',
    ];
    final spans = <int>{};
    for (var i = 0; i < 1500; i++) {
      String build(String Function(String kind) tag) {
        final shared = Random(i);
        return [
          for (var n = 0, length = 20 + shared.nextInt(220); n < length; n++)
            switch (shared.nextInt(24)) {
              0 => tag('pause'),
              1 => tag('spell'),
              2 => tag('digits'),
              3 => tag('say'),
              _ => words[shared.nextInt(words.length)],
            },
        ].join();
      }

      String wide(String kind) {
        final space = ' ' * random.nextInt(30);
        return switch (kind) {
          'pause' => '[$space PAUSE$space ${1 + random.nextInt(5)}.125$space]',
          'spell' => '{$space Spell$space:$space SMITH$space}',
          'digits' => '{$space DIGITS:${space}07 9$space}',
          _ => '{say$space:$space read$space|$space red$space}',
        };
      }

      final short = build(
        (kind) => const {
          'pause': '[pause 1]',
          'spell': '{spell:SMITH}',
          'digits': '{digits:07 9}',
          'say': '{say:read|red}',
        }[kind]!,
      );
      final parts = spokenParts(short);
      spans.add(parts.length);
      expect(spokenParts(build(wide)), parts, reason: short);
    }
    expect(spans.length, greaterThan(20));
  });

  test(
    'chuỗi Unicode bất kỳ không làm bộ tách, bản đọc hay transcript ném',
    () {
      final random = Random(273);
      const odd = [
        'ſ', '\u212A', 'ı', 'İ', 'ß', 'ẞ', 'ﬀ', 'Ǆ', '①', '⑩', '½', '²', '٣', //
        '𝟘',
        '𝓐',
        'Ⅷ',
        '\uD800',
        '\uDC00',
        '\uFEFF',
        '\u200B',
        '\u2028',
        '\u0301',
        '\u00A0', '\u0085', '\u0000', '한', 'א', '👩‍👩‍👧',
      ];
      const syntax = [
        '[', ']', '{', '}', ':', '|', ' ', '1', '.', ',', 'pause', 'spell', //
        'digits', 'say', '{spell:', '{digits:', '{say:', '[pause ', 'a|b}', '}',
        '{ſpell:A}', '{ſay:a|b}', '{digitſ:12}', '[pauſe 3]', 'Mr.', '£', '-',
      ];
      for (var i = 0; i < 6000; i++) {
        final text = [
          for (var n = random.nextInt(30); n > 0; n--)
            switch (random.nextInt(6)) {
              0 => odd[random.nextInt(odd.length)],
              1 => String.fromCharCode(random.nextInt(0x10000)),
              _ => syntax[random.nextInt(syntax.length)],
            },
        ].join();
        try {
          for (final tag in parseTags(text)) {
            for (final zeroAsOh in [false, true]) {
              final options = TagOptions(
                doubleDigits: zeroAsOh,
                zeroAsOh: zeroAsOh,
              );
              if (tag.problem == null) {
                tag.spelling(options, Accent.uk);
                tag.digitWords(options);
              }
            }
          }
          transcriptText(text);
          splitSentences(text).forEach(readSentence);
        } on Object catch (error) {
          fail('$error với ${text.codeUnits}');
        }
      }
    },
  );

  test('thay một tag bằng một từ thường cùng chỗ không đổi số câu', () {
    final random = Random(274);
    const tags = [
      ('{spell:B}', 'Banana'), ('{spell:SMITH}', 'Smith'), //
      ('{spell:i}', 'inner'), ('{say:X|music}', 'Xylo'),
      ('{say:Mr|mister}', 'Mister'), ('{say:no|know}', 'never'),
      ('{digits:2}', '2nd'), ('{digits:07 9}', '07th'),
      ('{say:U.S.|us}', 'United'), ('{say:st|saint}', 'stone'),
    ];
    const words = [
      'We went ', 'to ', 'the ', 'Dr. ', '. ', '? ', '! ', '... ', ', ', //
      '" ', '."  ', 'a ', 'No. ', 'Plan ', 'or ', '\n', 'They ', 'yes ', '5 ',
    ];
    for (var i = 0; i < 4000; i++) {
      final tagged = StringBuffer();
      final plain = StringBuffer();
      for (var n = 2 + random.nextInt(14); n > 0; n--) {
        if (random.nextInt(3) == 0) {
          final (tag, word) = tags[random.nextInt(tags.length)];
          final end = const ['. ', ' ', '? ', '.', ', '][random.nextInt(5)];
          tagged.write('$tag$end');
          plain.write('$word$end');
        } else {
          final word = words[random.nextInt(words.length)];
          tagged.write(word);
          plain.write(word);
        }
      }
      expect(
        splitSentences('$tagged').length,
        splitSentences('$plain').length,
        reason: '$tagged',
      );
    }
  });
}
