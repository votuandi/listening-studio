/// Đổi chữ tiếng Anh thành âm vị, không dùng espeak-ng.
///
/// Bản tạm chuyển từ thử nghiệm US-02 để engine đọc được câu đơn giản. US-16 đưa
/// tệp này vào `packages/text_prep`, sửa các lỗi đã ghi ở
/// `docs/spikes/us-02-g2p.md` và chuẩn hoá số, giờ, viết tắt trước khi gọi.
///
/// Nguồn phát âm duy nhất là CMUdict (BSD-2-Clause, giọng Mỹ). Giọng Anh-Anh
/// suy ra bằng luật và bảng ngoại lệ viết tay trong tệp này. Thuần Dart.
library;

import '../../domain/project.dart';

enum G2pSource { exception, dictionary, suffix, spelling, compound }

class Pronunciation {
  const Pronunciation(this.phonemes, this.source);

  /// Ký hiệu của Kokoro (xem EN_PHONES.md trong hexgrad/misaki).
  final String phonemes;
  final G2pSource source;
}

class SentencePhonemes {
  const SentencePhonemes(this.phonemes, this.unknown);
  final String phonemes;

  /// Từ không đọc được. App phải báo cho người dùng, không được bỏ qua.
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

  Pronunciation? word(String text, Accent accent) {
    final lower = text.toLowerCase().replaceAll('’', "'");
    final w = _loanwords[lower] ?? lower;
    final special = (accent == Accent.uk ? _ukWords : _usWords)[w];
    if (special != null) return Pronunciation(special, G2pSource.exception);
    final entry = _find(w);
    if (entry == null) return null;
    final phones = _normalise(w, entry.phones);
    return Pronunciation(
      accent == Accent.uk ? _british(w, phones) : _american(phones),
      entry.source,
    );
  }

  /// [text] đã qua TextPrep: số, giờ, viết tắt phải thành chữ trước.
  SentencePhonemes sentence(String text, Accent accent) {
    final out = StringBuffer();
    final unknown = <String>[];
    final tokens = [
      // Giữ cả từ có dấu và ký hiệu: thứ không đọc được phải vào unknown, không
      // được cắt vụn hay bỏ im lặng.
      for (final m in RegExp(
        r"[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}]+)*|[,.!?;:]|[&%@#*/\p{S}]",
        unicode: true,
      ).allMatches(text))
        m[0]!,
    ];
    final weak = accent == Accent.uk ? _ukWeak : _usWeak;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (',.!?;:'.contains(token)) {
        out.write(token);
        continue;
      }
      final lower = token.toLowerCase();
      var phonemes = _isLetterA(tokens, i)
          ? 'ˈA'
          : weak[lower] ?? word(token, accent)?.phonemes;
      if (phonemes == null) {
        unknown.add(token);
        continue;
      }
      if (lower == 'the' && i + 1 < tokens.length) {
        final next = word(tokens[i + 1], accent)?.phonemes ?? '';
        if (RegExp('^[ˈˌ]?[$_vowelSymbols]').hasMatch(next)) phonemes = 'ði';
      }
      if (out.isNotEmpty) out.write(' ');
      out.write(phonemes);
    }
    return SentencePhonemes(out.toString(), unknown);
  }

  /// Chữ cái A ("Room A is", "The answer is A."), không phải mạo từ.
  static bool _isLetterA(List<String> tokens, int i) {
    if (tokens[i].toLowerCase() != 'a') return false;
    if (i + 1 == tokens.length || ',.!?;:'.contains(tokens[i + 1])) return true;
    return tokens[i] == 'A' && i > 0 && !',.!?;:'.contains(tokens[i - 1]);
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
      return [
        ...stem,
        ...switch (stem.last) {
          'S' || 'Z' || 'SH' || 'ZH' || 'CH' || 'JH' => const ['IX', 'Z'],
          'P' || 'T' || 'K' || 'F' || 'TH' => const ['S'],
          _ => const ['Z'],
        },
      ];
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
  r'hasn|last|laugh|mask|mast(?!ur)|nasty|outcast|overcast|outlast|passport|pass(?:$|'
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
