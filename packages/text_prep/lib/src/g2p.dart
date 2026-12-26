/// Đổi chữ tiếng Anh thành âm vị, không dùng espeak-ng.
///
/// Nguồn phát âm duy nhất là CMUdict (BSD-2-Clause, giọng Mỹ). Giọng Anh-Anh
/// suy ra bằng luật và bảng ngoại lệ viết tay trong tệp này. Thuần Dart.
library;

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'letter_sounds.dart';
import 'split.dart';
import 'vietnamese_names.dart';

/// Giọng tiếng Anh: Anh-Mỹ hoặc Anh-Anh.
enum Accent { us, uk }

/// Tăng mỗi khi sửa luật hay bảng phát âm: cùng một chữ có thể ra âm thanh khác,
/// nên khoá cache (US-24) phải gồm số này.
const g2pVersion = 1;

enum G2pSource { exception, dictionary, suffix, spelling, compound, name }

class Pronunciation {
  const Pronunciation(this.phonemes, this.source);

  /// Ký hiệu của Kokoro (xem EN_PHONES.md trong hexgrad/misaki).
  final String phonemes;
  final G2pSource source;
}

class SentencePhonemes {
  const SentencePhonemes(this.phonemes, this.unknown);
  final String phonemes;

  /// Từ lạ, theo đúng thứ tự trong câu: chữ cái Latinh thì vẫn được đọc theo
  /// cách đoán, chữ số và ký hiệu thì không có trong [phonemes]. App phải báo
  /// cho giáo viên nghe lại.
  final List<String> unknown;
}

typedef _Entry = ({List<String> phones, G2pSource source});

class G2p {
  G2p(this._dict);

  /// Đọc nội dung `cmudict.dict`; chỉ lấy cách đọc đầu tiên của mỗi từ.
  factory G2p.parse(String cmudict) {
    final dict = <String, String>{};
    for (final line in cmudict.split('\n')) {
      final space = line.indexOf(' ');
      if (space <= 0 || line.startsWith(';')) continue;
      final word = line.substring(0, space);
      if (word.endsWith(')')) continue;
      dict[word] = line.substring(space + 1).split('#').first.trim();
    }
    return G2p(dict);
  }

  final Map<String, String> _dict;

  /// Cách đọc của một từ đứng riêng, `null` khi là từ lạ.
  Pronunciation? word(String text, Accent accent) {
    final lower = _lower(_compose(text));
    return _known(lower, accent) ??
        (_name(lower) == null
            ? null
            : Pronunciation(_nameSounds(lower, accent), G2pSource.name));
  }

  /// [text] là bản đọc của một câu, đã qua `explain`. Câu có từ lạ vẫn đọc được;
  /// các từ đó nằm trong [SentencePhonemes.unknown].
  SentencePhonemes sentence(String text, Accent accent) {
    final out = StringBuffer();
    final unknown = <String>[];
    final tokens = _tokens(_compose(text));
    final names = _names(tokens);
    // Câu viết hoa toàn bộ thì chữ hoa không còn nghĩa là viết tắt.
    final isShouting =
        !tokens.any(_lowercase.hasMatch) && tokens.where(_isWord).length > 2;
    final weak = accent == Accent.uk ? _ukWeak : _usWeak;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (_stops.contains(token)) {
        out.write(token);
        continue;
      }
      if (_openers.contains(token) || _closers.contains(token)) continue;
      final lower = _lower(token);
      String? phonemes;
      if (_isLetterA(tokens, i)) {
        phonemes = 'ˈA';
      } else if (_isSpelled(token, isShouting: isShouting)) {
        final isPlural = _pluralAcronym.hasMatch(token);
        phonemes = _spell(
          isPlural ? lower.substring(0, lower.length - 1) : lower,
          accent,
        );
        if (isPlural) phonemes += 'z';
      } else if (names.contains(i)) {
        phonemes = _nameSounds(lower, accent);
      } else {
        phonemes = weak[lower] ?? _known(lower, accent)?.phonemes;
        if (phonemes == null) {
          unknown.add(token);
          phonemes = _guess(lower, accent);
          if (phonemes == null) continue;
        }
      }
      if (lower == 'the' && i + 1 < tokens.length) {
        final next = word(tokens[i + 1], accent)?.phonemes ?? '';
        if (_startsWithVowel.hasMatch(next)) phonemes = 'ði';
      }
      if (out.isNotEmpty) out.write(' ');
      out.write(phonemes);
      // "7 p.m." ở cuối câu: dấu chấm cũng là dấu hết câu.
      if (token.endsWith('.') && tokens.skip(i + 1).every(_closers.contains)) {
        out.write('.');
      }
    }
    return SentencePhonemes(out.toString(), unknown);
  }

  /// Từ, dấu câu, ngoặc. Giữ cả từ có dấu và ký hiệu: thứ không đọc được phải
  /// vào danh sách từ lạ, không được cắt vụn hay bỏ im lặng.
  static List<String> _tokens(String text) => [
    for (final m in _token.allMatches(text))
      switch (m[0]!) {
        '"' => m.start == 0 || ' (['.contains(text[m.start - 1]) ? '“' : '”',
        final token => token,
      },
  ];

  /// Chữ cái A ("Room A is", "The answer is A."), không phải mạo từ.
  static bool _isLetterA(List<String> tokens, int i) {
    final token = tokens[i];
    if (token == 'A-') return true;
    if (token != 'A' && token != 'a') return false;
    if (i + 1 == tokens.length) return true;
    final next = tokens[i + 1];
    if (_stops.contains(next) || _closers.contains(next)) return true;
    if (token == 'a') return false;
    final follower = next.toLowerCase();
    if (follower == 'is' || follower == 'was') return true;
    if (const {'and', 'or', 'to'}.contains(follower) &&
        i + 2 < tokens.length &&
        _singleLetter.hasMatch(tokens[i + 2])) {
      return true;
    }
    final previous = i > 0 ? tokens[i - 1] : '.';
    if (_stops.contains(previous) || _openers.contains(previous)) return false;
    // Tiêu đề viết hoa từng chữ: "Buy A Car".
    return letterLabels.contains(previous.toLowerCase()) ||
        !(_capitalised.hasMatch(previous) && _capitalised.hasMatch(next));
  }

  /// Đọc từng chữ cái: "p.m.", "UK", "THPT", "www".
  static bool _isSpelled(String token, {required bool isShouting}) {
    if (_dotted.hasMatch(token) || token == 'www') return true;
    if (_pluralAcronym.hasMatch(token)) return true;
    if (_acronyms.contains(token)) return !isShouting;
    return _uppercase.hasMatch(token) &&
        token.length > 1 &&
        token.length < 6 &&
        !_wordsWithoutVowel.contains(token) &&
        (!_vowelLetter.hasMatch(token) || _vowelsOnly.hasMatch(token));
  }

  String _spell(String text, Accent accent) {
    final letters = text.replaceAll('.', '').split('');
    return [
      for (final (i, letter) in letters.indexed)
        // Nhấn chữ cuối: p.m. là "pee EM".
        i < letters.length - 1
            ? _letter(letter, accent).replaceAll('ˈ', 'ˌ')
            : _letter(letter, accent),
    ].join();
  }

  String _letter(String letter, Accent accent) => switch (letter) {
    'a' => 'ˈA',
    'z' when accent == Accent.uk => 'zˈɛd',
    _ => _pronounce(letter, letterNames[letter]!.split(' '), accent),
  };

  /// Vị trí các tên Việt Nam trong câu.
  static Set<int> _names(List<String> tokens) {
    final names = <int>{};
    var i = 0;
    while (i < tokens.length) {
      final start = i;
      var isCertain = false;
      while (i < tokens.length) {
        final lower = _lower(tokens[i]);
        if (!_capitalised.hasMatch(tokens[i]) || _name(lower) == null) break;
        isCertain =
            isCertain ||
            !ambiguousNames.contains(lower) ||
            _notAscii.hasMatch(lower);
        i++;
      }
      if (isCertain) names.addAll([for (var j = start; j < i; j++) j]);
      if (i == start) i++;
    }
    return names;
  }

  static List<String>? _name(String lower) =>
      vietnameseNames[_fold(lower.replaceFirst(_possessive, ''))]?.split(' ');

  String _nameSounds(String lower, Accent accent) {
    final phones = _name(lower)!;
    return _plain([
      ...phones,
      if (_possessive.hasMatch(lower)) ..._pluralEnding(phones.last),
    ], accent);
  }

  /// Đọc đoán một từ lạ theo mặt chữ; `null` khi không có chữ cái Latinh nào.
  String? _guess(String lower, Accent accent) {
    final plain = _fold(lower);
    if (!_latin.hasMatch(plain)) return null;
    // Một từ dài vô lý thường là chuỗi gõ bừa.
    if (!_vowelLetter.hasMatch(plain)) {
      return _spell(plain.replaceAll("'", ''), accent);
    }
    return _known(plain, accent)?.phonemes ??
        _pronounce(plain, letterSounds(plain), accent);
  }

  Pronunciation? _known(String lower, Accent accent) {
    final w = _loanwords[lower] ?? lower;
    if (_exception(w, accent) case final phonemes?) {
      return Pronunciation(phonemes, G2pSource.exception);
    }
    final entry = _find(w);
    if (entry == null) return null;
    return Pronunciation(_pronounce(w, entry.phones, accent), entry.source);
  }

  /// Bảng ngoại lệ áp cho cả dạng thêm đuôi: "schedule" kéo theo "scheduled".
  static String? _exception(String w, Accent accent) {
    final table = accent == Accent.uk ? _ukWords : _usWords;
    if (table[w] case final phonemes?) return phonemes;
    String? stem(int cut, [String add = '']) {
      final s = '${w.substring(0, w.length - cut)}$add';
      return s.length < 4 ? null : table[s];
    }

    if (w.length < 5) return null;
    final weak = accent == Accent.uk ? 'ɪ' : 'ᵻ';
    if (w.endsWith("'s") || (w.endsWith('s') && !w.endsWith('ss'))) {
      final base =
          stem(w.endsWith("'s") ? 2 : 1) ??
          (w.endsWith('ies') ? stem(3, 'y') : null);
      if (base == null) return null;
      if (RegExp(r'[szʃʒʧʤ]$').hasMatch(base)) return '$base${weak}z';
      return RegExp(r'[ptkfθ]$').hasMatch(base) ? '${base}s' : '${base}z';
    }
    if (w.endsWith('ed')) {
      final base = _verbStem(stem(1), stem(2), w);
      if (base == null) return null;
      if (RegExp(r'[td]$').hasMatch(base)) return '$base${weak}d';
      return RegExp(r'[pkfθsʃʧ]$').hasMatch(base) ? '${base}t' : '${base}d';
    }
    if (w.endsWith('ing')) {
      final base = _verbStem(stem(3, 'e'), stem(3), w);
      if (base == null) return null;
      final linking =
          accent == Accent.uk &&
          RegExp(r'[əː]$').hasMatch(base) &&
          RegExp('re?ing').hasMatch(w);
      return '$base${linking ? 'ɹ' : ''}ɪŋ';
    }
    return null;
  }

  /// Danh từ và động từ nhấn khác nhau (record, import) thì để CMUdict đọc.
  static String? _verbStem(String? withE, String? plain, String w) =>
      _stressShift.any(w.startsWith) ? null : withE ?? plain;

  static String _pronounce(String w, List<String> phones, Accent accent) {
    final normal = _normalise(w, phones);
    return accent == Accent.uk ? _british(w, normal) : _american(normal);
  }

  _Entry? _find(String w) {
    final direct = _lookup(w);
    if (direct != null) return (phones: direct, source: G2pSource.dictionary);
    final suffixed = _suffix(w, _lookup);
    if (suffixed != null) return (phones: suffixed, source: G2pSource.suffix);
    for (final (pattern, american) in _britishSpelling) {
      if (!w.contains(pattern)) continue;
      final us = w.replaceFirstMapped(pattern, (m) => american(m));
      final phones = _lookup(us) ?? _suffix(us, _lookup);
      if (phones != null) return (phones: phones, source: G2pSource.spelling);
    }
    final compound = _compound(w) ?? _suffix(w, _compound);
    if (compound == null) return null;
    return (phones: compound, source: G2pSource.compound);
  }

  List<String>? _lookup(String w) => _dict[w]?.split(' ');

  List<String>? _suffix(String w, List<String>? Function(String) find) {
    List<String>? first(Iterable<String> stems) {
      for (final s in stems) {
        if (s.length < 2) continue;
        if (find(s) case final phones?) return phones;
      }
      return null;
    }

    String cut(int n) => w.length > n ? w.substring(0, w.length - n) : '';
    // stopp -> stop
    Iterable<String> undouble(String s) => [
      if (s.length > 2 && s[s.length - 1] == s[s.length - 2])
        s.substring(0, s.length - 1),
    ];

    if (w.endsWith("'s") || (w.endsWith('s') && !w.endsWith('ss'))) {
      final stem = first([
        if (w.endsWith("'s"))
          cut(2)
        else ...[
          cut(1),
          if (w.endsWith('ies')) '${cut(3)}y',
          if (w.endsWith('es')) cut(2),
        ],
      ]);
      if (stem == null) return null;
      return [...stem, ..._pluralEnding(stem.last)];
    }
    if (w.endsWith('ed')) {
      final stem = first([
        cut(1),
        cut(2),
        ...undouble(cut(2)),
        if (w.endsWith('ied')) '${cut(3)}y',
      ]);
      if (stem == null) return null;
      return [
        ...stem,
        ...switch (stem.last) {
          'T' || 'D' => const ['IX', 'D'],
          'P' || 'K' || 'F' || 'TH' || 'S' || 'SH' || 'CH' => const ['T'],
          _ => const ['D'],
        },
      ];
    }
    if (w.endsWith('ing')) {
      final stem = first([cut(3), '${cut(3)}e', ...undouble(cut(3))]);
      return stem == null ? null : [...stem, 'IH0', 'NG'];
    }
    if (w.endsWith('ly')) {
      final stem = first([cut(2)]);
      if (stem == null) return null;
      return [...stem, if (stem.last != 'L') 'L', 'IY0'];
    }
    return null;
  }

  List<String>? _compound(String w) {
    for (var i = 3; i <= w.length - 3; i++) {
      final a = _lookup(w.substring(0, i));
      final b = _lookup(w.substring(i));
      if (a != null && b != null) {
        return [...a, for (final p in b) p.replaceAll('1', '2')];
      }
    }
    return null;
  }
}

List<String> _pluralEnding(String last) => switch (last) {
  'S' || 'Z' || 'SH' || 'ZH' || 'CH' || 'JH' => const ['IX', 'Z'],
  'P' || 'T' || 'K' || 'F' || 'TH' => const ['S'],
  _ => const ['Z'],
};

/// Cắt âm vị của một câu thành các phần mà model đọc được trong một lần, ưu tiên
/// cắt ở dấu câu. Phần chỉ có dấu câu thì bỏ.
List<String> splitPhonemes(String phonemes, int max) => [
  for (final part in splitLong(phonemes, max))
    if (_anySound.hasMatch(part)) part,
];

final _anySound = RegExp(r'\p{L}', unicode: true);
final _notAscii = RegExp(r'[^\x00-\x7F]');
final _marks = RegExp(r'\p{M}+', unicode: true);

String _compose(String text) =>
    _notAscii.hasMatch(text) ? unorm.nfc(text) : text;

String _lower(String text) => text.toLowerCase().replaceAll('’', "'");

/// Bỏ dấu: "nguyễn" thành "nguyen".
String _fold(String lower) => _notAscii.hasMatch(lower)
    ? unorm
          .nfd(lower)
          .replaceAll(_marks, '')
          .replaceAllMapped(
            RegExp('[đðøłıæœß]'),
            (m) => const {
              'đ': 'd', 'ð': 'd', 'ø': 'o', 'ł': 'l', 'ı': 'i', 'æ': 'ae', //
              'œ': 'oe', 'ß': 'ss',
            }[m[0]]!,
          )
    : lower;

const _stops = {',', '.', '!', '?', ';', ':'};
const _openers = {'“', '‘', '(', '[', '{', '«'};
const _closers = {'”', ')', ']', '}', '»'};
final _token = RegExp(
  // Viết tắt có chấm phải đứng trước từ thường.
  r'(?<![\p{L}\p{N}])\p{L}(?:\.\p{L})+(?![\p{L}\p{N}])\.?|'
  // "A-level", "A-four": chữ cái A.
  r'(?<![\p{L}\p{N}])A-(?=\p{L})|'
  r"[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}]+)*|"
  r'[,.!?;:]|["“”‘()\[\]{}«»]|[&%@#*/\p{S}]',
  unicode: true,
);
final _dotted = RegExp(r'^[A-Za-z](?:\.[A-Za-z])+\.?$');
final _latin = RegExp(r"^[a-z]+(?:'[a-z]+)*$", caseSensitive: false);

/// "CDs", "MPs", "GCSEs".
final _pluralAcronym = RegExp(r'^[A-Z]{2,4}s$');
final _uppercase = RegExp(r'^[A-Z]+$');
final _lowercase = RegExp(r'\p{Ll}', unicode: true);
final _capitalised = RegExp(r'^\p{Lu}', unicode: true);
final _singleLetter = RegExp(r'^[A-Z]$');
final _vowelLetter = RegExp('[aeiouy]', caseSensitive: false);
final _vowelsOnly = RegExp(r'^[AEIOU]+$');
final _possessive = RegExp(r"'s$");
final _startsWithVowel = RegExp('^[ˈˌ]?[$_vowelSymbols]');

bool _isWord(String token) => _anySound.hasMatch(token);

/// Chữ viết tắt mà CMUdict đọc như một từ ("it", "us") hoặc không có.
const _acronyms = {
  'AI',
  'AIO',
  'API',
  'CO',
  'DIY',
  'EFL',
  'ESL',
  'FAQ',
  'GCSE',
  'ID',
  'IP',
  'IQ', //
  'IT', 'LED', 'MA', 'MIT', 'NGO', 'PE', 'SOS', 'SUV', 'UFO', 'UN', 'URL',
  'US', 'USSR',
};
const _wordsWithoutVowel = {'HMM', 'MM', 'MMM', 'SHH', 'MR', 'MRS', 'MS', 'DR'};

/// Từ đổi trọng âm theo từ loại; bảng ngoại lệ chỉ ghi dạng danh từ, tính từ.
const _stressShift = {
  'record', 'import', 'permit', 'progress', 'contrast', 'subject', //
  'separat', 'perfect', 'live', 'wind', 'process',
};

/// Gộp các cách ghi không nhất quán của CMUdict.
List<String> _normalise(String w, List<String> phones) {
  final p = [...phones];
  final n = p.length;
  // Đuôi -es, -ed khi là AH0, khi là IH0.
  if (n > 2 &&
      (p[n - 2] == 'AH0' || p[n - 2] == 'IH0') &&
      ((p[n - 1] == 'Z' && RegExp(r"(es|'s)$").hasMatch(w)) ||
          (p[n - 1] == 'D' && w.endsWith('ed')))) {
    p[n - 2] = 'IX';
  }
  final primary = [
    for (var i = 0; i < p.length; i++)
      if (p[i].endsWith('1')) i,
  ];
  if (primary.length > 1) {
    // CMUdict ghi hai trọng âm chính: baseball nhấn đầu, thirteen nhấn cuối.
    final last = RegExp(r'(teen|eer|ese|ette|[ai]tion)s?$').hasMatch(w);
    primary.remove(last ? primary.last : primary.first);
    for (final i in primary) {
      p[i] = p[i].replaceAll('1', '2');
    }
  }
  for (var i = 0; i < p.length; i++) {
    final next = i + 1 < p.length ? p[i + 1] : null;
    final after = i + 2 < p.length ? p[i + 2] : null;
    if (next != 'R') continue;
    // hear là IY R, near là IH R; poor là UW R, tour là UH R.
    p[i] = p[i].replaceFirst('IY', 'IH').replaceFirst('UW', 'UH');
    // tire là AY R, fire là AY ER.
    if (RegExp('A[YW]').hasMatch(p[i]) && !_isVowel(after)) {
      p[i + 1] = 'ER0';
    }
  }
  return p;
}

const _vowelSymbols = 'AIOQWYaæɑɒɔəɛɜɪiʊuʌᵊᵻ';

const _consonants = {
  'B': 'b', 'CH': 'ʧ', 'D': 'd', 'DH': 'ð', 'F': 'f', 'G': 'ɡ', //
  'HH': 'h', 'JH': 'ʤ', 'K': 'k', 'L': 'l', 'M': 'm', 'N': 'n',
  'NG': 'ŋ', 'P': 'p', 'R': 'ɹ', 'S': 's', 'SH': 'ʃ', 'T': 't',
  'TH': 'θ', 'V': 'v', 'W': 'w', 'Y': 'j', 'Z': 'z', 'ZH': 'ʒ',
};

const _usVowels = {
  'AA': 'ɑ', 'AE': 'æ', 'AH': 'ʌ', 'AO': 'ɔ', 'AW': 'W', 'AY': 'I', //
  'EH': 'ɛ', 'ER': 'ɜɹ', 'EY': 'A', 'IH': 'ɪ', 'IX': 'ᵻ', 'IY': 'i',
  'OW': 'O', 'OY': 'Y', 'UH': 'ʊ', 'UW': 'u',
};

const _ukVowels = {
  'AA': 'ɒ', 'AE': 'a', 'AH': 'ʌ', 'AO': 'ɔː', 'AW': 'W', 'AY': 'I', //
  'EH': 'ɛ', 'ER': 'ɜː', 'EY': 'A', 'IH': 'ɪ', 'IX': 'ɪ', 'IY': 'iː',
  'OW': 'Q', 'OY': 'Y', 'UH': 'ʊ', 'UW': 'uː',
};

bool _isVowel(String? phone) =>
    phone != null && _usVowels.containsKey(_base(phone));

String _base(String phone) => phone.replaceAll(RegExp(r'\d'), '');

String _stress(String phone) =>
    phone.endsWith('1') ? 'ˈ' : (phone.endsWith('2') ? 'ˌ' : '');

/// Schwa trước l, n cuối âm tiết: bottle, student.
bool _syllabic(List<String> p, int i) =>
    p[i] == 'AH0' &&
    i > 0 &&
    !_isVowel(p[i - 1]) &&
    p[i - 1] != 'R' &&
    i + 1 < p.length &&
    (p[i + 1] == 'L' || p[i + 1] == 'N') &&
    (i + 2 == p.length || !_isVowel(p[i + 2]));

/// Đọc thẳng từng âm, không suy luật Anh-Anh từ mặt chữ. Dùng cho tên Việt.
String _plain(List<String> p, Accent accent) => [
  for (final phone in p)
    if (!_isVowel(phone))
      _consonants[phone]
    else if (phone == 'AH0')
      'ə'
    else
      _stress(phone) +
          (accent == Accent.us
              ? _usVowels[_base(phone)]!
              : phone.startsWith('AA')
              ? 'ɑː'
              : _ukVowels[_base(phone)]!),
].join();

String _american(List<String> p) {
  final out = StringBuffer();
  for (var i = 0; i < p.length; i++) {
    final phone = p[i];
    final next = i + 1 < p.length ? p[i + 1] : null;
    if (!_isVowel(phone)) {
      final flap =
          phone == 'T' &&
          i > 0 &&
          (_isVowel(p[i - 1]) || p[i - 1] == 'R') &&
          _isVowel(next) &&
          _stress(next!).isEmpty &&
          !(next == 'AH0' && i + 2 < p.length && p[i + 2] == 'N');
      out.write(flap ? 'ɾ' : _consonants[phone]);
    } else if (_syllabic(p, i)) {
      out.write('ᵊ');
    } else {
      out.write(_stress(phone));
      out.write(switch (phone) {
        'AH0' => 'ə',
        'ER0' => 'əɹ',
        _ => _usVowels[_base(phone)],
      });
    }
  }
  return out.toString();
}

String _british(String w, List<String> p) {
  final out = StringBuffer();
  final letters = _vowelLetters(w);
  final vowels = [
    for (var i = 0; i < p.length; i++)
      if (_isVowel(p[i])) i,
  ];
  for (var i = 0; i < p.length; i++) {
    final phone = p[i];
    final next = i + 1 < p.length ? p[i + 1] : null;
    final after = i + 2 < p.length ? p[i + 2] : null;
    if (!_isVowel(phone)) {
      // Anh-Anh chỉ đọc r trước nguyên âm.
      if (phone != 'R' || _isVowel(next)) out.write(_consonants[phone]);
      continue;
    }
    if (_syllabic(p, i) && !(p[i + 1] == 'L' && w.endsWith('ile'))) {
      out.write('ᵊ');
      continue;
    }
    // Chữ cái ứng với nguyên âm này, null khi không ghép 1–1 được.
    final spelled = letters.length == vowels.length
        ? letters[vowels.indexOf(i)]
        : null;
    final base = _base(phone);
    final beforeR = next == 'R';
    final linkingR = beforeR && _isVowel(after);
    final vowel = switch (base) {
      'ER' when phone.endsWith('0') => 'ə',
      'ER' when _isVowel(next) && _shortU.hasMatch(w) => 'ʌ',
      'AO' || 'EH'
          when !phone.endsWith('1') && linkingR && after!.startsWith('IY') =>
        'ə', // secretary, category
      'OW' when phone.endsWith('2') && w.endsWith('ony') => 'ə', // ceremony
      'AE' when phone == 'AE0' && RegExp('^a[dcps]').hasMatch(w) => 'ə',
      'AA' when beforeR => linkingR && w.contains('or') ? 'ɒ' : 'ɑː',
      'AO' when linkingR && _shortO.hasMatch(w) => 'ɒ',
      'AO' when beforeR => 'ɔː',
      'AO' when next == 'NG' || _cough.hasMatch(w) => 'ɒ',
      'AO' when spelled == null ? _longO.hasMatch(w) : spelled != 'o' =>
        RegExp('(?<!al)(w|wh|qu)a(?!l(?!l?[aeiou])|r|w|ter)').hasMatch(w)
            ? 'ɒ'
            : 'ɔː',
      'AO' => 'ɒ',
      'AA' when RegExp('au[dg]|ough|aw').hasMatch(w) && !_cough.hasMatch(w) =>
        'ɔː',
      'AA' when spelled != null && spelled.startsWith('a') =>
        RegExp('(w|wh|qu)a').hasMatch(w) ? 'ɒ' : 'ɑː',
      'EH' || 'AE' || 'EY' when beforeR => switch (w) {
        _ when !linkingR => 'ɛː',
        _ when _shortA.hasMatch(w) => 'a',
        _ when RegExp('er[aeiouyr]').hasMatch(w) => 'ɛ',
        _ => 'ɛː',
      },
      'IH' || 'IY' when beforeR =>
        linkingR && RegExp('irr|iri|ira|yri|yra').hasMatch(w) ? 'ɪ' : 'ɪə',
      'UH' when beforeR => _yod(w, p, i) ? 'jʊə' : 'ʊə',
      'UW' when _yod(w, p, i) => 'juː',
      'AE' when _bath.hasMatch(w) => 'ɑː',
      'AH' when phone == 'AH0' && next == 'L' && w.endsWith('ile') => 'I',
      'AH' || 'IH' when next == 'Z' && RegExp('i[sz]ation').hasMatch(w) => 'I',
      'AH' when phone == 'AH0' => spelled == 'i' && next != 'L' ? 'ɪ' : 'ə',
      'IY' when !phone.endsWith('1') && next == null => 'i',
      'IY' when phone == 'IY0' => 'i',
      'IY' when phone == 'IY1' && next == 'AH0' && after != 'M' =>
        'ɪ', // idea, theatre
      _ => _ukVowels[base]!,
    };
    if (vowel.startsWith('j')) {
      out.write('j${_stress(phone)}${vowel.substring(1)}');
    } else {
      out.write('${_stress(phone)}$vowel');
    }
    if (base == 'ER' && _isVowel(next)) out.write('ɹ');
  }
  return out.toString();
}

/// new, student, during: Anh-Anh có /j/ sau t, d, n.
bool _yod(String w, List<String> p, int i) =>
    i > 0 &&
    const {'T', 'D', 'N'}.contains(p[i - 1]) &&
    RegExp('[tdn](u|ew|eu)').hasMatch(w);

final _shortO = RegExp(
  'orr|foreign|forest|orange|florid|florence|(?:auth|maj|min|pri)ority|'
  'histori|moral|coral|oracle|origin',
);
final _shortU = RegExp('(?<![fpc]|bl)urr|curren|our|oro|orr');
final _longO = RegExp('a[lu]|aw|ough|wa|oad');
final _cough = RegExp(
  'cough|trough|because|sausage|austr|cauli|quali|laur|ogue',
);
final _shortA = RegExp('arr|ari[ts]|ara[cdgl]|arab|arac|apar');

/// Từ có /ɑː/ ở miền nam nước Anh mà giọng Mỹ đọc /æ/.
final _bath = RegExp(
  r'^(?:after|aft$|answer|ask|aunt|bask|bath|behalf|blast|branch|brass|broadcast|'
  r'calf|calves|can.?t$|cast|castle|chance|chant|clasp|class(?!i)|command|craft|'
  r'dance|dancing|dancer|demand|disaster|draft|enhance|example|fast(?!en)|flask|'
  r'forecast|france|gasp|giraffe|glance|glass|grant|graph|grasp|grass|half|halves|'
  r'last|laugh|mask|mast(?!ur)|nasty|outcast|overcast|outlast|passport|pass(?:$|'
  r'ed|es|ing$|er|word)|past(?:$|ime|or|ure)|path|plant(?!ation)|plaster|podcast|raft|'
  r'rather|sample|shan.?t|slant|staff|task|vast|advan(?:ce|tage)|aircraft|'
  r'handicraft|bypass|surpass|underpass|classroom|photograph$|paragraph|autograph|'
  r'telegraph)|(?:glass|class|graph|craft|path|bath|staff|plant|grass|cast)(?:es|s|ed)?$',
);

/// Nhóm chữ nguyên âm theo thứ tự, bỏ e câm cuối từ và u trong qu.
List<String> _vowelLetters(String w) {
  var s = w.replaceAll('qu', 'q').replaceFirst(RegExp('^y'), '');
  s = s.replaceFirst(RegExp(r'(?<=[aeiouy][^aeiouy]+)e(?=s?$)'), '');
  return [for (final m in RegExp('[aeiouy]+').allMatches(s)) m[0]!];
}

final _britishSpelling = <(RegExp, String Function(Match))>[
  (RegExp('programme'), (_) => 'program'),
  (RegExp('jewellery'), (_) => 'jewelry'),
  (RegExp('our'), (_) => 'or'),
  (RegExp(r'is(?=(?:e|ed|er|ers|es|ing|ation|ations)$)'), (_) => 'iz'),
  (RegExp(r'ys(?=(?:e|ed|es|ing)$)'), (_) => 'yz'),
  (RegExp(r'tre(?=s?$)'), (_) => 'ter'),
  (RegExp(r'll(?=(?:ed|ing|er|ers)$)'), (_) => 'l'),
  (RegExp(r'ogue(?=s?$)'), (_) => 'og'),
  (RegExp(r'ence(?=s?$)'), (_) => 'ense'),
  (RegExp('grey'), (_) => 'gray'),
  (RegExp('metre'), (_) => 'meter'),
];

/// Từ mượn có dấu mà bản không dấu trong CMUdict đọc đúng. Từ có dấu khác, nhất
/// là tên Việt, là từ lạ: bỏ dấu rồi tra sẽ đọc sai mà không báo.
const _loanwords = {
  'café': 'cafe', 'cafés': 'cafes', 'naïve': 'naive', 'cliché': 'cliche', //
  'décor': 'decor', 'façade': 'facade', 'fiancé': 'fiance',
  'fiancée': 'fiancee', 'entrée': 'entree', 'purée': 'puree',
};

/// Từ mà mục đầu của CMUdict không hợp với bài nghe. Từ đồng tự (lead, record)
/// lấy một cách đọc; chọn theo ngữ cảnh là việc của TextPrep hoặc từ điển riêng.
const _usWords = {
  'covid': 'kˈOvɪd',
  'vlog': 'vlˈɑɡ',
  'tiktok': 'tˈɪktˌɑk',
  'zalo': 'zˈɑlO',
  'engineering': 'ˌɛnʤənˈɪɹɪŋ',
  'inventory': 'ˈɪnvəntˌɔɹi',
  'convert': 'kənvˈɜɹt',
  'yeah': 'jˈɛə',
  'ielts': 'ˈIˌɛlts',
  'toeic': 'tˈOɪk',
  'toefl': 'tˈOfəl',
  'ms': 'mˈɪz',
  'hmm': 'hˈʌm',
  'mm': 'ˈʌm',
  'mmm': 'ˈʌm',
  'shh': 'ʃˈʌ',
  'org': 'ˈɔɹɡ',
  "shan't": 'ʃˈænt',
  'résumé': 'ɹˈɛzəmˌA',
  'a': 'ə',
  'the': 'ðə',
  'subject': 'sˈʌbʤɛkt',
  'subjects': 'sˈʌbʤɛkts',
  'thirty': 'θˈɜɹɾi',
  'discount': 'dˈɪskˌWnt',
  'discounts': 'dˈɪskˌWnts',
  'especially': 'ɪspˈɛʃəli',
  'sometimes': 'sˈʌmtˌImz',
  'update': 'ˈʌpdˌAt',
  'email': 'ˈimˌAl',
  'emails': 'ˈimˌAlz',
  'survey': 'sˈɜɹvˌA',
  'surveys': 'sˈɜɹvˌAz',
  'lead': 'lˈid',
  'live': 'lˈɪv',
  'lives': 'lˈIvz',
  'wind': 'wˈɪnd',
  'winds': 'wˈɪndz',
  'leisure': 'lˈiʒəɹ',
  'diamond': 'dˈImənd',
  'without': 'wɪðˈWt',
  'tissue': 'tˈɪʃu',
  'tissues': 'tˈɪʃuz',
  'research': 'ɹˈisəɹʧ',
  'record': 'ɹˈɛkəɹd',
  'records': 'ɹˈɛkəɹdz',
  'read': 'ɹˈid',
  'use': 'jˈuz',
  'close': 'klˈOz',
  'closed': 'klˈOzd',
  'increase': 'ɪnkɹˈis',
  'import': 'ˈɪmpˌɔɹt',
  'perfect': 'pˈɜɹfɪkt',
  'permit': 'pˈɜɹmˌɪt',
  'separate': 'sˈɛpəɹət',
  'wound': 'wˈund',
  'yoghurt': 'jˈOɡəɹt',
  'pyjamas': 'pəʤˈɑməz',
  'concrete': 'kˈɑnkɹˌit',
  'massage': 'məsˈɑʒ',
  'liberal': 'lˈɪbəɹəl',
  'raw': 'ɹˈɔ',
};

/// Từ mà Anh-Anh đọc khác hẳn, luật ở trên không suy ra được.
const _ukWords = {
  'covid': 'kˈQvɪd',
  'vlog': 'vlˈɒɡ',
  'tiktok': 'tˈɪktɒk',
  'zalo': 'zˈɑːlQ',
  'engineering': 'ˌɛnʤɪnˈɪəɹɪŋ',
  'inventory': 'ˈɪnvəntəɹi',
  'convert': 'kənvˈɜːt',
  'yeah': 'jˈɛə',
  'ielts': 'ˈIˌɛlts',
  'toeic': 'tˈQɪk',
  'toefl': 'tˈQfᵊl',
  'ms': 'mˈɪz',
  'hmm': 'hˈʌm',
  'mm': 'ˈʌm',
  'mmm': 'ˈʌm',
  'shh': 'ʃˈʌ',
  'org': 'ˈɔːɡ',
  "shan't": 'ʃˈɑːnt',
  'cause': 'kˈɔːz',
  'auction': 'ˈɔːkʃᵊn',
  'graphic': 'ɡɹˈafɪk',
  'status': 'stˈAtəs',
  'beta': 'bˈiːtə',
  'guarantee': 'ɡˌaɹəntˈiː',
  'warranty': 'wˈɒɹənti',
  'whatever': 'wɒtˈɛvə',
  'somewhat': 'sˈʌmwɒt',
  'webmaster': 'wˈɛbmɑːstə',
  'para': 'pˈaɹə',
  'résumé': 'ɹˈɛzjʊmA',
  'a': 'ə',
  'the': 'ðə',
  'subject': 'sˈʌbʤɛkt',
  'subjects': 'sˈʌbʤɛkts',
  'thirty': 'θˈɜːti',
  'discount': 'dˈɪskWnt',
  'discounts': 'dˈɪskWnts',
  'especially': 'ɪspˈɛʃəli',
  'sometimes': 'sˈʌmtImz',
  'update': 'ˈʌpdAt',
  'email': 'ˈiːmAl',
  'emails': 'ˈiːmAlz',
  'survey': 'sˈɜːvA',
  'surveys': 'sˈɜːvAz',
  'lead': 'lˈiːd',
  'live': 'lˈɪv',
  'lives': 'lˈIvz',
  'wind': 'wˈɪnd',
  'winds': 'wˈɪndz',
  'leisure': 'lˈɛʒə',
  'diamond': 'dˈIəmənd',
  'without': 'wɪðˈWt',
  'tissue': 'tˈɪʃuː',
  'tissues': 'tˈɪʃuːz',
  'research': 'ɹɪsˈɜːʧ',
  'record': 'ɹˈɛkɔːd',
  'records': 'ɹˈɛkɔːdz',
  'read': 'ɹˈiːd',
  'use': 'jˈuːz',
  'close': 'klˈQz',
  'closed': 'klˈQzd',
  'increase': 'ɪnkɹˈiːs',
  'import': 'ˈɪmpɔːt',
  'perfect': 'pˈɜːfɪkt',
  'permit': 'pˈɜːmɪt',
  'separate': 'sˈɛpəɹət',
  'wound': 'wˈuːnd',
  'yoghurt': 'jˈɒɡət',
  'yogurt': 'jˈɒɡət',
  'pyjamas': 'pəʤˈɑːməz',
  'concrete': 'kˈɒŋkɹiːt',
  'massage': 'mˈasɑːʒ',
  'liberal': 'lˈɪbəɹəl',
  'schedule': 'ʃˈɛdjuːl',
  'schedules': 'ʃˈɛdjuːlz',
  'garage': 'ɡˈaɹɑːʒ',
  'garages': 'ɡˈaɹɑːʒɪz',
  'address': 'ədɹˈɛs',
  'addresses': 'ədɹˈɛsɪz',
  'advertisement': 'ədvˈɜːtɪsmᵊnt',
  'advertisements': 'ədvˈɜːtɪsmᵊnts',
  'vehicle': 'vˈiːɪkᵊl',
  'vehicles': 'vˈiːɪkᵊlz',
  'february': 'fˈɛbɹuəɹi',
  'restaurant': 'ɹˈɛstəɹɒnt',
  'restaurants': 'ɹˈɛstəɹɒnts',
  'adult': 'ˈadʌlt',
  'adults': 'ˈadʌlts',
  'process': 'pɹˈQsɛs',
  'progress': 'pɹˈQɡɹɛs',
  'vitamin': 'vˈɪtəmɪn',
  'vitamins': 'vˈɪtəmɪnz',
  'tomato': 'təmˈɑːtQ',
  'tomatoes': 'təmˈɑːtQz',
  'vase': 'vˈɑːz',
  'clerk': 'klˈɑːk',
  'laboratory': 'ləbˈɒɹətəɹi',
  'privacy': 'pɹˈɪvəsi',
  'either': 'ˈIðə',
  'neither': 'nˈIðə',
  'cafe': 'kˈafA',
  'ballet': 'bˈalA',
  'detail': 'dˈiːtAl',
  'details': 'dˈiːtAlz',
  'detailed': 'dˈiːtAld',
  'magazine': 'maɡəzˈiːn',
  'aluminium': 'aləmˈɪniəm',
  'zebra': 'zˈɛbɹə',
  'figure': 'fˈɪɡə',
  'figures': 'fˈɪɡəz',
  'configure': 'kənfˈɪɡə',
  'what': 'wˈɒt',
  'was': 'wˈɒz',
  'of': 'ˈɒv',
  'from': 'fɹˈɒm',
  'been': 'bˈiːn',
  'ate': 'ˈɛt',
  'again': 'əɡˈɛn',
  'poor': 'pˈɔː',
  'sure': 'ʃˈɔː',
  'your': 'jˈɔː',
  'insurance': 'ɪnʃˈɔːɹəns',
  'yours': 'jˈɔːz',
  'borough': 'bˈʌɹə',
  'thorough': 'θˈʌɹə',
  'banana': 'bənˈɑːnə',
  'bananas': 'bənˈɑːnəz',
  'tyre': 'tˈIə',
  'tyres': 'tˈIəz',
  'aeroplane': 'ˈɛːɹəplAn',
  'era': 'ˈɪəɹə',
  'duration': 'djʊɹˈAʃən',
  'contrast': 'kˈɒntɹɑːst',
  'raw': 'ɹˈɔː',
  'awesome': 'ˈɔːsəm',
  'premier': 'pɹˈɛmiə',
  'moustache': 'məstˈɑːʃ',
  'herb': 'hˈɜːb',
  'herbs': 'hˈɜːbz',
  'missile': 'mˈɪsIl',
  'niece': 'nˈiːs',
  'lieutenant': 'lɛftˈɛnənt',
  'aunt': 'ˈɑːnt',
  'tuna': 'ʧˈuːnə',
  'clothes': 'klˈQðz',
  'weekend': 'wˌiːkˈɛnd',
  'necessarily': 'nɛsəsˈɛɹəli',
  'primarily': 'pɹImˈɛɹəli',
  'route': 'ɹˈuːt',
  'routes': 'ɹˈuːts',
  'ski': 'skˈiː',
  'buffet': 'bˈʊfA',
  'cinema': 'sˈɪnəmə',
  'semi': 'sˈɛmi',
};

const _usWeak = {
  'the': 'ðə', 'a': 'ə', 'an': 'ən', 'and': 'ænd', 'to': 'tu', //
  'of': 'ʌv', 'for': 'fɔɹ', 'from': 'fɹʌm', 'can': 'kæn', 'was': 'wʌz',
  'at': 'æt', 'or': 'ɔɹ', 'are': 'ɑɹ', 'is': 'ɪz', 'as': 'æz',
  'her': 'hɜɹ', 'his': 'hɪz', 'your': 'jʊɹ', 'been': 'bɪn', 'were': 'wɜɹ',
};

const _ukWeak = {
  'the': 'ðə', 'a': 'ə', 'an': 'ən', 'and': 'and', 'to': 'tuː', //
  'of': 'ɒv', 'for': 'fɔː', 'from': 'fɹɒm', 'can': 'kan', 'was': 'wɒz',
  'at': 'at', 'or': 'ɔː', 'are': 'ɑː', 'is': 'ɪz', 'as': 'az',
  'her': 'hɜː', 'his': 'hɪz', 'your': 'jɔː', 'been': 'biːn', 'were': 'wɜː',
};

/// Đổi âm vị Mỹ của Kokoro sang IPA mà Kitten được huấn luyện.
String toKittenIpa(String phonemes) {
  var s = phonemes;
  const map = {
    'ɜɹ': 'ɜː', 'əɹ': 'ɚ', 'ʤ': 'dʒ', 'ʧ': 'tʃ', 'A': 'eɪ', 'I': 'aɪ', //
    'O': 'oʊ', 'W': 'aʊ', 'Y': 'ɔɪ', 'ᵊ': 'ə', 'ɑ': 'ɑː', 'u': 'uː',
    'ɔ': 'ɔː', 'ˈi': 'ˈiː', 'ɔːɪ': 'ɔɪ',
  };
  for (final MapEntry(:key, :value) in map.entries) {
    s = s.replaceAll(key, value);
  }
  return s;
}
