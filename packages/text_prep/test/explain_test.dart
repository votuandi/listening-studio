import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

import 'support/fixtures.dart';

Future<void> main() async {
  final vectors = await loadVectors();

  test('nhiều câu, nhiều đoạn: đúng từng câu, giữ ranh giới đoạn', () {
    expect(
      explain('It costs £20. Come at 3pm.\n\n***\n\nBye,\nTom.'),
      'It costs twenty pounds. Come at three p.m.\n\nBye, Tom.',
    );
    expect(explain(''), '');
    expect(explain(' \n '), '');
  });

  // Trường hợp ngoài bộ vector, chủ yếu là chỗ hai luật dễ giẫm lên nhau.
  for (final (input, spoken) in [
    ('In May 20 students came.', 'In May twenty students came.'),
    ('He sat. Sun is hot.', 'He sat. Sun is hot.'),
    ('I like Jan.', 'I like Jan.'),
    ('Our horse is called Max.', 'Our horse is called Max.'),
    ('Ask Dr. No.', 'Ask Doctor No.'),
    ('It costs £7.05.', 'It costs seven pounds and five pence.'),
    (
      'Scores of 100-1000 are fine.',
      'Scores of one hundred to one thousand are fine.',
    ),
    ('The score was 2:1.', 'The score was two to one.'),
    ('On 13/5 we met.', 'On the thirteenth of May we met.'),
    (
      'On 5/13/2023 we met.',
      'On the thirteenth of May twenty twenty-three we met.',
    ),
    (
      'Version 2.10.3 is out.',
      'Version two point one zero point three is out.',
    ),
    ('Use A4 paper.', 'Use A-four paper.'),
    (
      'A 5-km run, a 10-minute walk.',
      'A five kilometre run, a ten minute walk.',
    ),
    ('**Bold** and _____ blank.', 'Bold and blank.'),
    ('Our Wi-Fi is slow.', 'Our wifi is slow.'),
    ('He is 5\'6" tall.', 'He is five feet six tall.'),
    ('Mail\u200Bbox: £5\u00A0each', 'Mailbox: five pounds each'),
  ]) {
    test('"$input"', () => expect(explain(input), spoken));
  }

  test('5.000 từ tách câu và chuẩn hoá dưới 200 ms', () {
    final sentences = [for (final vector in vectors) vector.input];
    final text = StringBuffer();
    var words = 0;
    for (var i = 0; words < 5000; i++) {
      final input = sentences[i % sentences.length];
      text.write('$input\n\n');
      words += input.split(RegExp(r'\s+')).length;
    }
    final passage = text.toString();
    explain(passage);
    // Lấy lần nhanh nhất để máy bận không làm hỏng phép đo.
    var best = 1 << 30;
    for (var i = 0; i < 5; i++) {
      final watch = Stopwatch()..start();
      explain(passage);
      watch.stop();
      if (watch.elapsedMilliseconds < best) best = watch.elapsedMilliseconds;
    }
    printOnFailure('best: $best ms');
    expect(best, lessThan(200));
  });
}
