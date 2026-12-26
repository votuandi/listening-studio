@Tags(['vectors'])
library;

import 'dart:convert';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

import 'support/fixtures.dart';

Future<void> main() async {
  final file = await repoFile('test/fixtures/text_prep/tags.json');
  final vectors = (jsonDecode(file.readAsStringSync()) as List<Object?>)
      .cast<Map<String, Object?>>();

  for (final vector in vectors) {
    final input = vector['input']! as String;
    final note = vector['note'] as String?;
    test(jsonEncode(input), () {
      expect(transcriptText(input), vector['display'], reason: note);
      expect(
        [
          for (final tag in parseTags(input))
            if (tag.problem case final problem?)
              {
                'text': input.substring(tag.start, tag.end),
                'problem': problem.name,
              },
        ],
        vector['problems'] ?? isEmpty,
        reason: note,
      );
      final sentences = vector['sentences'] as List<Object?>?;
      if (sentences == null) return;
      final o = vector['options'] as Map<String, Object?>? ?? const {};
      final options = TagOptions(
        doubleLetters: o['doubleLetters'] as bool? ?? true,
        doubleDigits: o['doubleDigits'] as bool? ?? false,
        zeroAsOh: o['zeroAsOh'] as bool? ?? true,
      );
      final accent = vector['accent'] == 'uk' ? Accent.uk : Accent.us;
      expect(
        [
          for (final paragraph in splitParagraphs(input))
            for (final sentence in splitSentences(
              paragraph,
            ).map((s) => readSentence(s, options: options, accent: accent)))
              {
                'text': sentence.text,
                'parts': [
                  for (final part in sentence.parts)
                    [part.before.inMilliseconds, part.text],
                ],
                if (sentence.pauseAfter > Duration.zero)
                  'pauseAfter': sentence.pauseAfter.inMilliseconds,
              },
        ],
        sentences,
        reason: note,
      );
    });
  }

  test('mọi chữ cái đều đọc bằng tên, ở cả hai giọng', () async {
    final g2p = await loadG2p();
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    for (final accent in Accent.values) {
      final parts = readSentence('{spell:$alphabet}', accent: accent).parts;
      final sounds = [
        for (final part in parts)
          g2p
              .sentence(part.text, accent)
              .phonemes
              .replaceFirst(RegExp(r'\.$'), ''),
      ];
      expect(sounds, hasLength(26));
      expect(sounds.toSet(), hasLength(26));
      expect(sounds.first, 'ˈA', reason: 'không đọc như mạo từ');
      expect(sounds.last, accent == Accent.uk ? 'zˈɛd' : startsWith('zˈi'));
    }
  });

  test(
    'câu không có tag có đúng bản đọc như trước nên giữ khoá cache',
    () async {
      for (final vector in await loadVectors()) {
        for (final (i, sentence) in vector.sentences.indexed) {
          final read = readSentence(sentence);
          expect(read.parts.map((p) => p.text), [
            if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(sentence))
              vector.spoken[i],
          ]);
          expect(read.display, sentence);
        }
      }
    },
  );

  test('đổi tuỳ chọn chỉ làm đổi bản đọc của chữ có tag liên quan', () {
    const all = TagOptions();
    const noDouble = TagOptions(doubleLetters: false);
    const zero = TagOptions(zeroAsOh: false);
    expect(readsDifferently('A {spell:LL} b', all, noDouble), isTrue);
    expect(readsDifferently('A {spell:LA} b', all, noDouble), isFalse);
    expect(readsDifferently('Room 505', all, zero), isFalse);
    expect(readsDifferently('{digits:505}', all, zero), isTrue);
    expect(readsDifferently('{digits:505}', all, noDouble), isFalse);
  });

  test('tag dài quá thì báo lỗi, không làm câu vượt giới hạn', () {
    final text = '{spell:${'AB' * 300}} end.';
    expect(parseTags(text).single.problem, TagProblem.tooLong);
    for (final part in splitSentences(text)) {
      expect(part.length, lessThanOrEqualTo(maxSentenceLength));
    }
  });

  test('câu dài bị cắt quanh tag, không cắt trong tag', () {
    const tags = [
      '[pause 2]',
      '{say:one two, three|four five}',
      '{spell:AB CD}',
    ];
    for (var length = 370; length < 410; length++) {
      for (final tag in tags) {
        final text = '${'word ' * (length ~/ 5)}${'x' * (length % 5)} $tag end';
        final parts = splitSentences(text);
        expect(parts.where((part) => part.contains(tag)), hasLength(1));
        expect(parts.every((p) => p.length <= maxSentenceLength), isTrue);
      }
    }
  });
}
