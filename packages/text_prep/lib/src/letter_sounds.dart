/// Đoán âm của từ lạ theo mặt chữ, dạng ARPAbet. Chỉ là phương án cuối để câu
/// không bị thiếu từ; từ đọc theo cách này luôn được báo cho giáo viên.
library;

const letterNames = {
  'a': 'EY1', 'b': 'B IY1', 'c': 'S IY1', 'd': 'D IY1', 'e': 'IY1', //
  'f': 'EH1 F', 'g': 'JH IY1', 'h': 'EY1 CH', 'i': 'AY1', 'j': 'JH EY1',
  'k': 'K EY1', 'l': 'EH1 L', 'm': 'EH1 M', 'n': 'EH1 N', 'o': 'OW1',
  'p': 'P IY1', 'q': 'K Y UW1', 'r': 'AA1 R', 's': 'EH1 S', 't': 'T IY1',
  'u': 'Y UW1', 'v': 'V IY1', 'w': 'D AH1 B AH0 L Y UW0', 'x': 'EH1 K S',
  'y': 'W AY1', 'z': 'Z IY1',
};

/// Nhóm chữ, dài đứng trước. Nguyên âm chưa có số trọng âm.
final _graphemes = <(RegExp, String)>[
  for (final (pattern, sounds) in const [
    ('tion', 'SH AH0 N'), ('sion', 'ZH AH0 N'), ('tch', 'CH'), //
    ('dge', 'JH'), ('eigh', 'EY'), ('augh', 'AO'), ('ough', 'AO'),
    ('igh', 'AY'), ('air', 'EH R'), ('ear', 'IH R'), ('eer', 'IH R'),
    ('ph', 'F'), ('sh', 'SH'), ('ch', 'CH'), ('th', 'TH'), ('wh', 'W'),
    ('kn', 'N'), ('wr', 'R'), ('qu', 'K W'), ('ck', 'K'), ('gh', 'G'),
    ('ng(?![aeiouy])', 'NG'), ('ee|ea|ie', 'IY'), ('oo|ue|ew|eu', 'UW'),
    ('ou', 'AW'), ('ow|oa', 'OW'), ('ai|ay|ei|ey', 'EY'), ('oi|oy', 'OY'),
    ('au|aw', 'AO'), ('ar(?![aeiouy])', 'AA R'), ('or(?![aeiouy])', 'AO R'),
    ('(?:er|ir|ur)(?![aeiouy])', 'ER'),
    // e câm cuối từ làm nguyên âm trước nó thành âm dài.
    ('a(?=[^aeiouy]e\$)', 'EY'), ('e(?=[^aeiouy]e\$)', 'IY'),
    ('[iy](?=[^aeiouy]e\$)', 'AY'), ('o(?=[^aeiouy]e\$)', 'OW'),
    ('u(?=[^aeiouy]e\$)', 'UW'), ('(?<=[aeiouy].*)e\$', ''),
    ('a\$', 'AH'), ('[iye]\$', 'IY'), ('o\$', 'OW'), ('u\$', 'UW'),
    ('y(?=[aeiou])', 'Y'), ('a', 'AE'), ('e', 'EH'), ('[iy]', 'IH'),
    ('o', 'AA'), ('u', 'AH'), ('c(?=[eiy])', 'S'), ('g(?=[eiy])', 'JH'),
    // Phụ âm viết đôi đọc một lần.
    (r'([bcdfgklmnprstvz])\1', ''), ('b', 'B'), ('[ckq]', 'K'), ('d', 'D'),
    ('f', 'F'), ('g', 'G'), ('h', 'HH'), ('j', 'JH'), ('l', 'L'), ('m', 'M'),
    ('n', 'N'), ('p', 'P'), ('r', 'R'), ('s', 'S'), ('t', 'T'), ('v', 'V'),
    ('w', 'W'), ('x', 'K S'), ('z', 'Z'),
  ])
    (RegExp(pattern), sounds),
];
const _vowels = {
  'AA', 'AE', 'AH', 'AO', 'AW', 'AY', 'EH', 'ER', 'EY', 'IH', 'IY', 'OW', //
  'OY', 'UH', 'UW',
};

/// [word] viết thường, chỉ gồm a–z và dấu nháy, có ít nhất một nguyên âm. Nhấn
/// âm tiết đầu.
List<String> letterSounds(String word) {
  final text = word.replaceAll("'", '');
  final phones = <String>[];
  var isStressed = false;
  var i = 0;
  while (i < text.length) {
    final (length, sounds) = _match(text, i);
    for (final sound in sounds.split(' ')) {
      if (sound.isEmpty) continue;
      if (_vowels.contains(sound)) {
        phones.add('$sound${isStressed ? 0 : 1}');
        isStressed = true;
      } else {
        phones.add(sound);
      }
    }
    i += length;
  }
  return phones;
}

(int, String) _match(String text, int start) {
  for (final (pattern, sounds) in _graphemes) {
    final match = pattern.matchAsPrefix(text, start);
    // Phụ âm đôi: bỏ chữ đầu, chữ sau tự đọc.
    if (match != null) {
      return (match.groupCount > 0 ? 1 : match.end - start, sounds);
    }
  }
  return (1, '');
}
