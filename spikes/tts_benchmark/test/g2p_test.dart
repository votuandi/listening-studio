import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tts_benchmark/src/g2p.dart';
import 'package:tts_benchmark/src/g2p_check.dart';
import 'package:tts_benchmark/src/models.dart';

/// Vài dòng theo định dạng của CMUdict; bản đầy đủ do tool/fetch_g2p.py tải.
const _dict = '''
student S T UW1 D AH0 N T
bath B AE1 TH
water W AO1 T ER0
car K AA1 R
hurry HH ER1 IY0
worker W ER1 K ER0
area EH1 R IY0 AH0
near N IH1 R
home HH OW1 M
coffee K AA1 F IY0 # chú thích
box B AA1 K S
want W AA1 N T
want(2) W AO1 N T
open OW1 P AH0 N
work W ER1 K
stop S T AA1 P
study S T AH1 D IY0
neighbor N EY1 B ER0
organize AO1 R G AH0 N AY2 Z
sun S AH1 N
flower F L AW1 ER0
make M EY1 K
button B AH1 T AH0 N
judge JH AH1 JH
naive N AY2 IY1 V
''';

void main() {
  final g2p = G2p.parse(_dict);
  String? us(String w) => g2p.word(w, Accent.us)?.phonemes;
  String? uk(String w) => g2p.word(w, Accent.uk)?.phonemes;

  test('đổi ARPAbet sang âm vị Kokoro, giọng Mỹ', () {
    expect(us('student'), 'stˈudᵊnt');
    expect(us('water'), 'wˈɔɾəɹ', reason: 't giữa hai nguyên âm');
    expect(us('button'), 'bˈʌtᵊn');
    expect(us('hurry'), 'hˈɜɹi');
    expect(us('home'), 'hˈOm');
    expect(us('coffee'), 'kˈɑfi', reason: 'bỏ chú thích cuối dòng');
    expect(us('want'), 'wˈɑnt', reason: 'lấy cách đọc đầu tiên');
    expect(us('judge'), 'ʤˈʌʤ');
  });

  test('suy giọng Anh-Anh từ mục Anh-Mỹ', () {
    expect(uk('student'), 'stjˈuːdᵊnt');
    expect(uk('bath'), 'bˈɑːθ');
    expect(uk('water'), 'wˈɔːtə');
    expect(uk('car'), 'kˈɑː');
    expect(uk('hurry'), 'hˈʌɹi');
    expect(uk('worker'), 'wˈɜːkə');
    expect(uk('area'), 'ˈɛːɹiə');
    expect(uk('near'), 'nˈɪə');
    expect(uk('home'), 'hˈQm');
    expect(uk('coffee'), 'kˈɒfi');
    expect(uk('want'), 'wˈɒnt');
  });

  test('đuôi từ theo luật phát âm', () {
    expect(us('boxes'), 'bˈɑksᵻz');
    expect(us('students'), 'stˈudᵊnts');
    expect(us('homes'), 'hˈOmz');
    expect(us('wanted'), 'wˈɑntᵻd');
    expect(us('opened'), 'ˈOpᵊnd');
    expect(us('worked'), 'wˈɜɹkt');
    expect(us('stopped'), 'stˈɑpt');
    expect(us('stopping'), 'stˈɑpɪŋ');
    expect(us('making'), 'mˈAkɪŋ');
    expect(us('studies'), 'stˈʌdiz');
    expect(us('studied'), 'stˈʌdid');
    expect(us("student's"), 'stˈudᵊnts');
    expect(uk('wanted'), 'wˈɒntɪd');
    expect(g2p.word('students', Accent.us)!.source, G2pSource.suffix);
  });

  test('chính tả Anh và từ ghép', () {
    expect(us('neighbour'), 'nˈAbəɹ');
    expect(uk('neighbours'), 'nˈAbəz');
    expect(us('organise'), us('organize'));
    expect(us('sunflower'), 'sˈʌnflˌWəɹ');
    expect(g2p.word('sunflower', Accent.us)!.source, G2pSource.compound);
  });

  test('từ lạ trả về null để app báo, không im lặng bỏ qua', () {
    expect(us('nguyen'), isNull);
    expect(g2p.sentence('The nguyen water.', Accent.us).unknown, ['nguyen']);
  });

  test('từ có dấu được giữ nguyên vẹn, không cắt thành mảnh', () {
    final vi = g2p.sentence('Nguyễn Huệ, water.', Accent.us);
    expect(vi.unknown, ['Nguyễn', 'Huệ']);
    expect(vi.phonemes, ', wˈɔɾəɹ.');
    // Dạng Unicode tách dấu, hay gặp khi dán từ máy Apple.
    expect(g2p.sentence('Hue\u0323\u0302', Accent.us).unknown, [
      'Hue\u0323\u0302',
    ]);
    final loan = g2p.sentence('A résumé, a naïve café.', Accent.uk);
    expect(loan.unknown, isEmpty);
    expect(loan.phonemes, 'ə ɹˈɛzjʊmA, ə nˌIˈiːv kˈafA.');
    expect(us('résumé'), 'ɹˈɛzəmˌA');
  });

  test('ký hiệu không đọc được cũng bị báo', () {
    final s = g2p.sentence(r'Water & home: $5, 10%.', Accent.us);
    expect(s.unknown, ['&', r'$', '5', '10', '%']);
  });

  test('chữ cái A khác mạo từ a', () {
    String say(String t) => g2p.sentence(t, Accent.us).phonemes;
    expect(say('A car. A home.'), 'ə kˈɑɹ. ə hˈOm.');
    expect(say('Want a car.'), 'wˈɑnt ə kˈɑɹ.');
    expect(say('Open A.'), 'ˈOpᵊn ˈA.');
    expect(say('Home A, water'), 'hˈOm ˈA, wˈɔɾəɹ');
    expect(say('Stop A near home'), 'stˈɑp ˈA nˈɪɹ hˈOm');
    expect(say('A, A'), 'ˈA, ˈA');
    // Lời dẫn trực tiếp: "A" viết hoa vì mở câu.
    expect(say('Home, "A car."'), 'hˈOm, ə kˈɑɹ.');
  });

  test('câu giữ dấu câu và dùng dạng yếu của từ chức năng', () {
    final s = g2p.sentence('The student, the area.', Accent.us);
    expect(s.phonemes, 'ðə stˈudᵊnt, ði ˈɛɹiə.');
    expect(s.unknown, isEmpty);
  });

  test('cùng âm vị đổi được sang IPA của Kitten', () {
    expect(toKittenIpa(us('worker')!), 'wˈɜːkɚ');
    expect(toKittenIpa(us('judge')!), 'dʒˈʌdʒ');
    expect(toKittenIpa('bˈY fˈOɾO lˈi'), 'bˈɔɪ fˈoʊɾoʊ lˈiː');
  });

  group('đối chiếu với phiên âm viết tay', () {
    bool ok(String got, String ref, [Accent a = Accent.us]) =>
        matchesReference(got, ref, a);

    test('nhận khác biệt không làm đổi từ', () {
      expect(ok('stˈudᵊnt', 'ˈstuːdənt'), isTrue);
      expect(ok('wˈɔɾəɹ', 'ˈwɔːtər'), isTrue);
      expect(ok('bˈɑksᵻz', 'ˈbɑːksɪz'), isTrue, reason: 'ə và ɪ yếu');
      expect(ok('dˈɑɡ', 'dɔːɡ'), isTrue, reason: 'cot-caught ở Mỹ');
      expect(ok('mˈWntɪn', 'x / ˈmaʊntən', Accent.uk), isTrue);
    });

    test('bắt lỗi thật', () {
      expect(ok('stˈudᵊn', 'ˈstuːdənt'), isFalse, reason: 'mất âm cuối');
      expect(ok('studˈᵊnt', 'ˈstuːdənt'), isFalse, reason: 'sai trọng âm');
      expect(ok('bˈæθ', 'bɑːθ', Accent.uk), isFalse);
      expect(ok('dˈɒɡ', 'dɔːɡ', Accent.uk), isFalse);
      expect(ok('kˈɑɹ', 'kɔːr'), isFalse);
      expect(ok('lˈIv', 'lɪv'), isFalse);
      expect(ok('wɑntᵻd', 'ˈwɑːntɪd'), isFalse, reason: 'thiếu trọng âm');
    });
  });

  test('báo cáo đếm từ sai và từ không đọc được', () {
    final entries = parseWordList(
      'home\thoʊm\thəʊm\nbath\tbæθ\tbæθ\nnguyen\twɪn\twɪn\nwater\n\n# x\n',
    );
    final r = G2pReport.run(g2p, entries);
    expect(r.checked(Accent.us), 3);
    expect(r.wrong(Accent.us).map((e) => e.word), ['nguyen']);
    expect(r.wrong(Accent.uk).map((e) => e.word), ['bath', 'nguyen']);
    expect(r.passes, isFalse);
    expect(r.rows.last.verdict(Accent.us), Verdict.noReference);
  });

  test('ngưỡng 2% của AC3: 4/200 đạt, 5/200 không đạt', () {
    G2pReport of(int bad) => G2pReport.run(g2p, [
      for (var i = 0; i < 200; i++)
        i < bad
            ? const WordEntry('nguyen', us: 'wɪn', uk: 'wɪn')
            : const WordEntry('home', us: 'hoʊm', uk: 'həʊm'),
    ]);
    expect(of(4).passes, isTrue);
    expect(of(5).passes, isFalse);
  });

  test('danh sách đề thi có 200 từ khác nhau, đủ hai giọng', () {
    final list = parseWordList(
      File('assets/g2p/exam_words.tsv').readAsStringSync(),
    );
    expect(list.map((e) => e.word).toSet(), hasLength(200));
    expect(list, hasLength(200));
    expect(list.every((e) => e.us != null && e.uk != null), isTrue);
  });
}
