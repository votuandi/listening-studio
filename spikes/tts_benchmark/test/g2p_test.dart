import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tts_benchmark/src/g2p.dart';
import 'package:tts_benchmark/src/g2p_check.dart';

const _dict = '''
home HH OW1 M
bath B AE1 TH
water W AO1 T ER0
''';

void main() {
  final g2p = G2p.parse(_dict);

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
      'home\thoʊm\thəʊm\nbath\tbæθ\tbæθ\nxqzv\twɪn\twɪn\nwater\n\n# x\n',
    );
    final r = G2pReport.run(g2p, entries);
    expect(r.checked(Accent.us), 3);
    expect(r.wrong(Accent.us).map((e) => e.word), ['xqzv']);
    expect(r.wrong(Accent.uk).map((e) => e.word), ['bath', 'xqzv']);
    expect(r.passes, isFalse);
    expect(r.rows.last.verdict(Accent.us), Verdict.noReference);
  });

  test('ngưỡng 2% của AC3: 4/200 đạt, 5/200 không đạt', () {
    G2pReport of(int bad) => G2pReport.run(g2p, [
      for (var i = 0; i < 200; i++)
        i < bad
            ? const WordEntry('xqzv', us: 'wɪn', uk: 'wɪn')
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
