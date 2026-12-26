import 'package:text_prep/text_prep.dart';

/// So [phonemes] của Kokoro với phiên âm [reference].
///
/// Bỏ qua khác biệt không làm người nghe hiểu ra từ khác: trọng âm phụ, /ə/ và
/// /ɪ/ yếu, âm vỗ [ɾ], và /ɑ/–/ɔ/ ở giọng Mỹ khi không đứng trước r. Mọi khác
/// biệt khác, kể cả sai vị trí trọng âm chính, là đọc sai.
bool matchesReference(String phonemes, String reference, Accent accent) {
  final got = _canonical(
    phonemes
        .replaceAll('ɛː', 'E')
        .replaceAll('a', 'æ')
        .replaceAll(RegExp('[ɾʔ]'), 't')
        .replaceAll('ᵊ', 'ə')
        .replaceAll('ᵻ', 'ɪ'),
    accent,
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
    return _canonical(s, accent) == got;
  });
}

const _vowels = 'AIOQWYEæɑɒɔəɛɜɪiʊuʌ';

String _canonical(String ipa, Accent accent) {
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
    if (i != stressed && 'ɪʌ'.contains(sounds[i])) sounds[i] = 'ə';
    final beforeR = i + 1 < sounds.length && sounds[i + 1] == 'ɹ';
    if (accent == Accent.us && sounds[i] == 'ɔ' && !beforeR) sounds[i] = 'ɑ';
  }
  final position = vowels.indexOf(stressed);
  return '${sounds.join()}@$position';
}
