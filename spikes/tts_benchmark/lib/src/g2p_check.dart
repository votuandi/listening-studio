/// Đối chiếu G2P với phiên âm viết tay và lập báo cáo từ đọc sai (US-02).
library;

import 'g2p.dart';
import 'models.dart';

/// AC3 của US-02: sai tối đa 2% cho mỗi giọng.
const maxErrorRate = 0.02;

class WordEntry {
  const WordEntry(this.word, {this.us, this.uk});
  final String word;

  /// Phiên âm kiểu từ điển người học; nhiều cách đọc cách nhau bằng " / ".
  final String? us;
  final String? uk;

  String? reference(Accent a) => a == Accent.us ? us : uk;
}

/// Mỗi dòng là `từ` hoặc `từ<TAB>Anh-Mỹ<TAB>Anh-Anh`; `#` là chú thích.
List<WordEntry> parseWordList(String text) => [
  for (final line in text.split('\n').map((l) => l.trim()))
    if (line.isNotEmpty && !line.startsWith('#'))
      switch (line.split('\t')) {
        [final w, final us, final uk, ...] => WordEntry(w, us: us, uk: uk),
        [final w, ...] => WordEntry(w),
        [] => throw StateError('split luôn trả về ít nhất một phần'),
      },
];

enum Verdict { correct, wrong, unreadable, noReference }

class WordResult {
  const WordResult(this.entry, this.us, this.uk, {this.loose = false});
  final WordEntry entry;
  final Pronunciation? us;
  final Pronunciation? uk;
  final bool loose;

  Pronunciation? spoken(Accent a) => a == Accent.us ? us : uk;

  Verdict verdict(Accent a) {
    final got = spoken(a);
    if (got == null) return Verdict.unreadable;
    final reference = entry.reference(a);
    if (reference == null) return Verdict.noReference;
    return matchesReference(got.phonemes, reference, a, loose: loose)
        ? Verdict.correct
        : Verdict.wrong;
  }
}

class G2pReport {
  const G2pReport(this.rows);

  factory G2pReport.run(G2p g2p, List<WordEntry> words, {bool loose = false}) =>
      G2pReport([
        for (final e in words)
          WordResult(
            e,
            g2p.word(e.word, Accent.us),
            g2p.word(e.word, Accent.uk),
            loose: loose,
          ),
      ]);

  final List<WordResult> rows;

  /// Số từ kết luận được: có phiên âm đối chiếu hoặc không đọc được.
  int checked(Accent a) =>
      rows.where((r) => r.verdict(a) != Verdict.noReference).length;

  /// Từ đọc sai, gồm cả từ không đọc được.
  List<WordEntry> wrong(Accent a) => [
    for (final r in rows)
      if (r.verdict(a) case Verdict.wrong || Verdict.unreadable) r.entry,
  ];

  double errorRate(Accent a) =>
      checked(a) == 0 ? 0 : wrong(a).length / checked(a);

  bool get passes => Accent.values.every((a) => errorRate(a) <= maxErrorRate);
}

/// So [phonemes] của Kokoro với phiên âm [reference].
///
/// Bỏ qua khác biệt không làm người nghe hiểu ra từ khác: trọng âm phụ, /ə/ và
/// /ɪ/ yếu, âm vỗ [ɾ], và /ɑ/–/ɔ/ ở giọng Mỹ khi không đứng trước r. Mọi khác
/// biệt khác, kể cả sai vị trí trọng âm chính, là đọc sai.
///
/// [loose] coi mọi nguyên âm yếu là một, dùng khi đối chiếu với từ điển khác quy
/// ước (tool/holdout_words.py). Không dùng cho AC3.
bool matchesReference(
  String phonemes,
  String reference,
  Accent accent, {
  bool loose = false,
}) {
  final got = _canonical(
    phonemes
        .replaceAll('ɛː', 'E')
        .replaceAll('a', 'æ')
        .replaceAll(RegExp('[ɾʔ]'), 't')
        .replaceAll('ᵊ', 'ə')
        .replaceAll('ᵻ', 'ɪ'),
    accent,
    loose,
  );
  return reference.split('/').any((r) {
    var s = r.trim();
    const map = {
      'eɪ': 'A', 'aɪ': 'I', 'ɔɪ': 'Y', 'aʊ': 'W', 'oʊ': 'O', 'əʊ': 'Q', //
      'eə': 'E', 'tʃ': 'ʧ', 'dʒ': 'ʤ', 'r': 'ɹ', 'g': 'ɡ', 'e': 'ɛ',
    };
    for (final MapEntry(:key, :value) in map.entries) {
      s = s.replaceAll(key, value);
    }
    return _canonical(s, accent, loose) == got;
  });
}

const _vowels = 'AIOQWYEæɑɒɔəɛɜɪiʊuʌ';

String _canonical(String ipa, Accent accent, bool loose) {
  final sounds = <String>[];
  var stressed = -1;
  var pending = false;
  for (final c in ipa.replaceAll(RegExp('[ː ˌ]'), '').split('')) {
    if (c == 'ˈ') {
      pending = true;
      continue;
    }
    if (pending && _vowels.contains(c)) {
      stressed = sounds.length;
      pending = false;
    }
    sounds.add(c);
  }
  final vowels = [
    for (var i = 0; i < sounds.length; i++)
      if (_vowels.contains(sounds[i])) i,
  ];
  if (vowels.length == 1) stressed = vowels.single;
  for (final i in vowels) {
    final weak = loose ? 'ɪʌiʊuɛ' : 'ɪʌ';
    if (i != stressed && weak.contains(sounds[i])) sounds[i] = 'ə';
    final beforeR = i + 1 < sounds.length && sounds[i + 1] == 'ɹ';
    if (accent == Accent.us && sounds[i] == 'ɔ' && !beforeR) sounds[i] = 'ɑ';
  }
  final position = vowels.indexOf(stressed);
  var word = sounds.join();
  if (loose) {
    // attention nʃ/nʧ, usual uə/əwə, idea iə/ɪə.
    word = word
        .replaceAll('nʧə', 'nʃə')
        .replaceAll('əwə', 'əə')
        .replaceAll('iə', 'ɪə');
  }
  return '$word@$position';
}
