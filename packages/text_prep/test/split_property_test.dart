@Tags(['property'])
library;

import 'dart:math';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

import 'support/fixtures.dart';

const _pieces = [
  'Hello', 'the', 'Mr.', 'a.m.', 'e.g.', 'No.', '5', '3.5', '£2.50', '...', //
  '…', '.', '?', '!', '“', '”', '"', '(', ')', ',', 'I', 'J.', '1999.', '***',
  'U.S.',
  'Monday',
  'asked',
  'river,',
  "Tom's",
  '£1,250.50',
  '7:45pm',
  '12/5/2024',
  'chợ',
  'Đồng',
  'e\u0301',
  '😀',
  '[pause 2]',
  '\r\n',
  '\n',
  '\n\n',
  '\u00A0',
  ' ',
  ' ',
  ' ', ' ', '\t',
];

final _space = RegExp(r'\s+');

void main() {
  late G2p g2p;
  setUpAll(() async => g2p = await loadG2p());

  test('ghép lại đúng văn bản, không mất, không lặp', () {
    final random = Random(12);
    for (var i = 0; i < 2000; i++) {
      final text = [
        for (var n = random.nextInt(i % 5 == 0 ? 600 : 60); n > 0; n--)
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
        expect(sentence.length, lessThanOrEqualTo(maxSentenceLength));
      }
    }
  });

  test('bản đọc: cùng đầu vào cùng kết quả, không còn chữ số, mọi phần dưới '
      'giới hạn âm vị', () {
    final random = Random(16);
    var cut = 0;
    for (var i = 0; i < 1500; i++) {
      final text = [
        for (var n = random.nextInt(i % 5 == 0 ? 400 : 40); n > 0; n--)
          _pieces[random.nextInt(_pieces.length)],
      ].join(random.nextBool() ? ' ' : '');
      for (final paragraph in splitParagraphs(text)) {
        for (final sentence in splitSentences(paragraph)) {
          final spoken = explain(sentence);
          expect(explain(sentence), spoken);
          expect(spoken, isNot(contains(RegExp(r'\d'))), reason: sentence);
          for (final accent in Accent.values) {
            final phonemes = g2p.sentence(spoken, accent).phonemes;
            final parts = splitPhonemes(phonemes, 500);
            if (parts.length > 1) cut++;
            for (final part in parts) {
              expect(part.length, inInclusiveRange(1, 500));
            }
            expect(_sounds(parts.join()), _sounds(phonemes));
          }
        }
      }
    }
    expect(cut, greaterThan(5));
  });

  test('số, giờ, tiền, ngày, mã ngẫu nhiên đều thành chữ đọc được', () {
    final random = Random(1999);
    int n(int max) => random.nextInt(max);
    String two(int value) => '$value'.padLeft(2, '0');
    final formats = <String Function()>[
      () => '${n(24)}:${two(n(60))}${['', 'am', ' p.m.'][n(3)]}',
      () => '${1 + n(12)}${['am', 'pm', ' a.m.'][n(3)]}',
      () => '${r'£$€'[n(3)]}${n(3000)}${['', '.${two(n(100))}', 'm'][n(3)]}',
      () => '${n(2000000)}',
      () => '${1 + n(999)},${'${n(1000)}'.padLeft(3, '0')}',
      () => '${n(100)}.${n(1000)}',
      () => '${1 + n(28)}/${1 + n(12)}/${1900 + n(150)}',
      () => '${1 + n(28)} ${['May', 'Dec', 'August'][n(3)]} ${1900 + n(150)}',
      () => '${n(200)}${['th', '%', 'kg', ' km', '°C', ' ml', 'cm'][n(7)]}',
      () => '0${100 + n(900)} ${100 + n(900)} ${100 + n(900)}',
      () => '${['BA', 'A', 'Room ', 'C-'][n(4)]}${n(10000)}',
      () => '${n(20)}-${20 + n(20)}',
      () => '${1 + n(12)}/${1 + n(12)}',
      () => '${1 + n(23)}.${two(n(60))}-${1 + n(23)}.${two(n(60))}',
      () => '${two(n(100))}-${two(n(100))}-${two(n(100))}',
      () => "'${n(100)}'",
      () => '${['Mon', 'Tue', 'Wed.'][n(3)]}–${['Thu', 'Fri', 'Sun'][n(3)]}',
      () => '${['Jan', 'March', 'Sept.'][n(3)]}-${['Oct', 'Nov'][n(2)]}',
      () => '${['May', 'Jan'][n(2)]} ${1 + n(31)}',
      () => '£${n(90)}k-£${n(90)}k',
      () => '${1 + n(30)}${['A', 'b', 'AB'][n(3)]}',
    ];
    for (var i = 0; i < 3000; i++) {
      final item = formats[i % formats.length]();
      final spoken = explain('We saw $item here.');
      expect(spoken, matches(r'^We saw .+ here\.$'), reason: item);
      expect(spoken, isNot(contains(RegExp(r'[\d£$€%°]'))), reason: item);
      expect(
        g2p.sentence(spoken, Accent.uk).unknown,
        isEmpty,
        reason: '$item -> $spoken',
      );
    }
  });
}

/// Bỏ khoảng trắng và dấu câu: phần chỉ có dấu câu không cần đọc.
String _sounds(String phonemes) =>
    phonemes.replaceAll(RegExp(r'[\s,.!?;:]'), '');
