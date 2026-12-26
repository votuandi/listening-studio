@Tags(['vectors'])
library;

import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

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
        expect(
          parts.every((p) => transcriptText(p).length <= maxSentenceLength),
          isTrue,
        );
      }
    }
  });

  test('tên tag chỉ gồm chữ cái ASCII', () {
    for (final text in [
      'Hi {ſpell:A}.', '{ſay:a|b}', '{digitſ:12}', '[pauſe 3]', '{dıgits:1}', //
    ]) {
      expect(parseTags(text), isEmpty, reason: text);
      expect(transcriptText(text), text);
    }
  });

  test('đổi số giây không dời chỗ cắt của câu dài', () {
    String text(int seconds) =>
        'Go [pause $seconds] ${'cat ' * 95}now yes fine home.';
    List<List<String>> parts(String text) => [
      for (final sentence in splitSentences(text))
        [for (final part in readSentence(sentence).parts) part.text],
    ];
    expect(parts(text(10)), parts(text(1)));
    expect(parts(text(10)), hasLength(2));
  });

  group('chữ quanh hai tag liền nhau vẫn là hai từ', () {
    const pieces = {
      'digits': ('{digits:020}', 'oh, two, oh'),
      'digits khác': ('{digits:9}', 'nine'),
      'say': ('{say:cat|dog}', 'dog'),
      'say khác': ('{say:x|red}', 'red'),
    };
    for (final MapEntry(key: a, value: (first, firstRead)) in pieces.entries) {
      for (final MapEntry(key: b, value: (next, nextRead)) in pieces.entries) {
        test('$a rồi $b', () {
          final read = readSentence('Code $first$next.');
          expect(read.parts.single.text, 'Code $firstRead $nextRead.');
        });
      }
      test('$a cạnh spell', () {
        expect(
          [for (final p in readSentence('Code $first{spell:A}.').parts) p.text],
          ['Code $firstRead', 'A.'],
        );
        expect(
          [for (final p in readSentence('{spell:A}$first.').parts) p.text],
          ['A.', '$firstRead.'],
        );
      });
      test('$a cạnh dấu câu và chữ', () {
        expect(
          readSentence('So, $first, $first!').parts.single.text,
          'So, $firstRead, $firstRead!',
        );
        expect(readSentence('($first)').parts.single.text, contains(firstRead));
      });
    }
    test('digits cạnh chữ thường', () {
      expect(
        readSentence('Code{digits:12}now.').parts.single.text,
        'Code one, two now.',
      );
    });
    test('say là một phần của từ khi dính chữ, nhưng không dính số', () {
      expect(
        readSentence('Two {say:cat|dog}s.').parts.single.text,
        'Two dogs.',
      );
      expect(
        readSentence('Room 1{say:b|2}.').parts.single.text,
        readSentence('Room 1 2.').parts.single.text,
      );
    });
  });

  group('tag một ký tự trước dấu chấm vẫn là hết câu', () {
    for (final (text, count) in [
      ('The password was {spell:B}. Try again.', 2),
      ('I love {say:X|music}. She likes sports.', 2),
      ('It is {spell:I}. Yes.', 2),
      ('Press {digits:2}. Then wait.', 2),
      ('Meet {say:Mr|mister}. Then wait.', 2),
      ('Say {say:U.S|you ess}. army life', 2),
      ('Room {say:♥|love}. Next one.', 2),
      ('No. {digits:5} is here.', 1),
    ]) {
      test(text, () => expect(splitSentences(text), hasLength(count)));
    }
  });

  test('dấu rời và chữ dựng sẵn cho cùng ranh giới từ', () {
    for (final text in [
      '{say:a|café}{digits:2}', 'café{digits:2} ok', '{say:a|é}{say:b|ép}.', //
      '{digits:2}é.', 'Go to café. Then wait.', 'chợ{say:a|ấy} {spell:Ấ}.',
      'Look at É. Then wait.', 'We saw the café.We ate.',
    ]) {
      List<List<Object>> read(String text) => [
        for (final sentence in splitSentences(text))
          [
            for (final part in readSentence(sentence).parts)
              (part.before, unorm.nfc(part.text)),
          ],
      ];
      expect(read(unorm.nfd(text)), read(unorm.nfc(text)), reason: text);
    }
    expect(
      readSentence(unorm.nfd('{say:a|café}{digits:2}')).parts.single.text,
      isNot(contains('étwo')),
    );
  });

  group('tổng khoảng nghỉ trong một câu có giới hạn', () {
    List<TagProblem?> problems(String text) => [
      for (final tag in parseTags(text)) tag.problem,
    ];
    test('đúng mức thì được, vượt thì báo ở tag vượt', () {
      expect(problems('One [pause 60][pause 60] two.'), [null, null]);
      expect(problems('One [pause 60][pause 60][pause 0.1] two.'), [
        null,
        null,
        TagProblem.pauseTotal,
      ]);
      expect(
        problems('A [pause 60] b [pause 40] c [pause 30] d [pause 20] e'),
        [null, null, TagProblem.pauseTotal, null],
      );
      final many = problems('One${'[pause 60]' * 350}two');
      expect(many.where((p) => p == null), hasLength(2));
    });
    test('mỗi câu tính riêng', () {
      for (final gap in ['. ', '.\n', '\n\n']) {
        final text = 'one [pause 60] two [pause 60] three$gap' * 5;
        expect(countTagProblems(text), 0, reason: text);
      }
    });
    test('dòng trống tách câu cả khi mỗi đoạn chỉ có [pause N], nên cả bài và '
        'từng đoạn đã lưu báo cùng số lỗi', () {
      for (final (text, count) in [
        ('[pause 60]\n\n[pause 60]\n\n[pause 60] Hi.', 0),
        ('Hi.\n\n[pause 60]\n\n[pause 60]\n \n[pause 60]', 0),
        ('...\n\n[pause 60] [pause 50] [pause 40]\n\n[pause 60] Hi.', 1),
        ('[pause 60]\n[pause 60]\n[pause 60] Hi.', 1),
      ]) {
        expect(countTagProblems(text), count, reason: text);
        expect(
          splitParagraphs(text).map(countTagProblems).fold(0, (a, b) => a + b),
          count,
          reason: text,
        );
      }
    });
    test('không câu nào của bài đúng cú pháp nghỉ quá mức', () {
      final random = Random(5);
      for (var i = 0; i < 400; i++) {
        final text = [
          for (var n = random.nextInt(300); n > 0; n--)
            const [
              'a ', 'b', '. ', '\n\n', '\n', 'Mr. ', '[pause 60]', //
              '[pause 9]', ' ', '{spell:AB}', 'I. ',
            ][random.nextInt(11)],
        ].join();
        var fixed = text;
        while (countTagProblems(fixed) > 0) {
          final tag = parseTags(fixed).firstWhere((t) => t.problem != null);
          fixed = fixed.replaceRange(tag.start, tag.end, '');
        }
        for (final sentence in splitParagraphs(fixed).expand(splitSentences)) {
          final total = parseTags(sentence)
              .fold(Duration.zero, (sum, tag) => sum + tag.pause);
          expect(total, lessThanOrEqualTo(maxSentencePause), reason: fixed);
          expect(countTagProblems(sentence), 0);
        }
      }
    });
  });
}
