import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

import 'support/fixtures.dart';
import 'support/reference.dart';

/// Vài dòng theo định dạng của CMUdict; bản đầy đủ ở assets/g2p/.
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

  test('từ lạ vẫn được đọc đoán và vẫn bị báo', () {
    expect(us('blorfing'), isNull);
    final s = g2p.sentence('The blorfing water.', Accent.us);
    expect(s.unknown, ['blorfing']);
    expect(s.phonemes, 'ðə blˈɔɹfɪŋ wˈɔɾəɹ.');
    // Không có nguyên âm thì đọc từng chữ cái.
    final spelled = g2p.sentence('Xqzv water.', Accent.us);
    expect(spelled.unknown, ['Xqzv']);
    expect(spelled.phonemes, 'ˌɛkskjˌuzˌivˈi wˈɔɾəɹ.');
  });

  test('từ có dấu không bị cắt thành mảnh', () {
    final s = g2p.sentence('Beyoncé, water.', Accent.us);
    expect(s.unknown, ['Beyoncé']);
    expect(s.phonemes.split(' '), hasLength(2));
    final loan = g2p.sentence('A résumé, a naïve café.', Accent.uk);
    expect(loan.unknown, isEmpty);
    expect(loan.phonemes, 'ə ɹˈɛzjʊmA, ə nˌIˈiːv kˈafA.');
    expect(us('résumé'), 'ɹˈɛzəmˌA');
  });

  test('dạng Unicode tách dấu đọc như dạng ghép', () {
    for (final (split, joined) in [
      ('Hue\u0323\u0302', 'Huệ'),
      ('cafe\u0301', 'café'),
    ]) {
      final a = g2p.sentence(split, Accent.uk);
      final b = g2p.sentence(joined, Accent.uk);
      expect(a.phonemes, b.phonemes);
      expect(a.unknown, isEmpty);
      expect(b.unknown, isEmpty);
    }
  });

  test('chữ số, ký hiệu và chữ không phải Latinh bị báo', () {
    final s = g2p.sentence(r'Water & home: $5, 10% 你好 🙂.', Accent.us);
    expect(s.unknown, ['&', r'$', '5', '10', '%', '你好', '🙂']);
    expect(s.phonemes, 'wˈɔɾəɹ hˈOm:,.');
  });

  test('tên Việt không dấu: đọc theo bảng, tên trùng từ tiếng Anh xét tên bên '
      'cạnh', () {
    String say(String t) {
      final s = g2p.sentence(t, Accent.us);
      expect(s.unknown, isEmpty, reason: t);
      return s.phonemes;
    }

    for (final name in [
      'Anh', 'Huong', 'Tuan', 'Ngoc', 'Khanh', 'Hieu', 'Phuong', 'Quynh', //
      'Nguyen', 'Danang',
    ]) {
      expect(say(name), isNotEmpty);
      expect(say('$name’s home'), say("$name's home"));
      expect(say(name.toUpperCase()), say(name));
    }
    expect(say('Nguyễn'), say('Nguyen'));
    expect(say('Nguyen Van Son'), 'wˈɪn vˈɑn sˈɔn');
    // Một mình "Son" là từ tiếng Anh, không có trong từ điển nhỏ này.
    expect(g2p.sentence('Son', Accent.us).unknown, ['Son']);
  });

  test('viết tắt đọc từng chữ cái', () {
    String say(String t) => g2p.sentence(t, Accent.us).phonemes;
    expect(say('Water 7 p.m. home').split(' '), contains('pˌiˈɛm'));
    expect(say('home p.m.'), 'hˈOm pˌiˈɛm.');
    expect(say('THPT'), 'tˌiˌAʧpˌitˈi');
    expect(say('Want CDs'), 'wˈɑnt sˌidˈiz');
    expect(say('Want US water'), 'wˈɑnt jˌuˈɛs wˈɔɾəɹ');
    expect(g2p.sentence('z', Accent.uk).phonemes, 'zˈɛd');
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
    expect(say('Home "A car near home."'), 'hˈOm ə kˈɑɹ nˈɪɹ hˈOm.');
    expect(say('A is near.'), startsWith('ˈA '));
    expect(say('A or B'), startsWith('ˈA '));
    expect(say('Want A Car'), 'wˈɑnt ə kˈɑɹ', reason: 'tiêu đề');
    expect(say('Room A Car'), endsWith(' ˈA kˈɑɹ'));
    expect(say('(A) home'), 'ˈA hˈOm');
    expect(say('A-level'), startsWith('ˈA '));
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

  group('với CMUdict đầy đủ', () {
    late G2p full;
    setUpAll(() async => full = await loadG2p());
    String say(String w, Accent accent) => full.word(w, accent)!.phonemes;

    test('200 từ đề thi khớp phiên âm đối chiếu của US-02', () async {
      final file = await repoFile(
        'spikes/tts_benchmark/assets/g2p/exam_words.tsv',
      );
      final rows = [
        for (final line in file.readAsLinesSync())
          if (line.isNotEmpty && !line.startsWith('#')) line.split('\t'),
      ];
      expect(rows, hasLength(200));
      for (final [word, usReference, ukReference] in rows) {
        for (final (accent, reference) in [
          (Accent.us, usReference),
          (Accent.uk, ukReference),
        ]) {
          expect(
            matchesReference(say(word, accent), reference, accent),
            isTrue,
            reason: '$word ${accent.name}: ${say(word, accent)}, $reference',
          );
        }
      }
    });

    test('các lỗi đã ghi ở docs/spikes/us-02-g2p.md', () {
      // Phiên âm do agent viết, chưa có người kiểm.
      for (final (word, usReference, ukReference) in [
        ('engineering', 'endʒəˈnɪrɪŋ', 'endʒɪˈnɪərɪŋ'),
        ('inventory', 'ˈɪnvəntɔːri', 'ˈɪnvəntəri'),
        ('convert', 'kənˈvɜːrt', 'kənˈvɜːt'),
        ('cause', null, 'kɔːz'),
        ('causes', null, 'ˈkɔːzɪz'),
        ('auction', null, 'ˈɔːkʃən'),
        ('graphic', null, 'ˈgræfɪk'),
        ('graphics', null, 'ˈgræfɪks'),
        ('status', null, 'ˈsteɪtəs'),
        ('beta', null, 'ˈbiːtə'),
        ('guarantee', null, 'gærənˈtiː'),
        ('guaranteed', null, 'gærənˈtiːd'),
        ('warranty', null, 'ˈwɒrənti'),
        ('whatever', null, 'wɒtˈevə'),
        ('somewhat', null, 'ˈsʌmwɒt'),
        ('webmaster', null, 'ˈwebmɑːstə'),
        ('para', null, 'ˈpærə'),
        ('scheduled', 'ˈskedʒuːld / ˈskedʒʊld', 'ˈʃedjuːld'),
        ('scheduling', null, 'ˈʃedjuːlɪŋ'),
        ('laboratories', null, 'ləˈbɒrətəriz'),
        ("hasn't", null, 'ˈhæzənt'),
      ]) {
        for (final (accent, reference) in [
          (Accent.us, usReference),
          (Accent.uk, ukReference),
        ]) {
          if (reference == null) continue;
          expect(
            matchesReference(say(word, accent), reference, accent),
            isTrue,
            reason: '$word ${accent.name}: ${say(word, accent)}',
          );
        }
      }
      for (final accent in Accent.values) {
        expect(say('yeah', accent), 'jˈɛə');
      }
    });

    test('đuôi của từ ngoại lệ không áp nhầm trọng âm danh từ cho động từ', () {
      expect(say('record', Accent.uk), 'ɹˈɛkɔːd');
      expect(say('recorded', Accent.uk), 'ɹəkˈɔːdɪd');
      expect(say('separated', Accent.uk), 'sˈɛpəɹˌAtɪd');
    });

    test('mọi phút trong ngày đều đọc được', () {
      for (var hour = 0; hour < 24; hour++) {
        for (var minute = 0; minute < 60; minute++) {
          for (final period in ['', ' am', ' p.m.']) {
            final time = '$hour:${'$minute'.padLeft(2, '0')}$period';
            final spoken = explain('At $time we left.');
            expect(spoken, isNot(contains(RegExp(r'\d'))));
            expect(
              full.sentence(spoken, Accent.uk).unknown,
              isEmpty,
              reason: '$time -> $spoken',
            );
          }
        }
      }
    });
  });

  test('cắt âm vị theo giới hạn của model, ưu tiên dấu câu', () {
    expect(splitPhonemes('ab cd, ef gh', 8), ['ab cd,', 'ef gh']);
    expect(splitPhonemes('ab cd ef gh', 8), ['ab cd ef', 'gh']);
    expect(splitPhonemes('abcdefghij', 4), ['abcd', 'efgh', 'ij']);
    expect(splitPhonemes('ab. . . .', 3), ['ab.']);
    expect(splitPhonemes('', 4), isEmpty);
  });
}
