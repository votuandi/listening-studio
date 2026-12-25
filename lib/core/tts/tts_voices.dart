import '../../domain/project.dart';
import '../../domain/voice_pack.dart';

enum VoiceGender { female, male }

/// Một giọng đọc và vị trí của nó trong model.
class TtsVoice {
  const TtsVoice(
    this.id,
    this.name,
    this.pack,
    this.speaker,
    this.accent,
    this.gender,
  );

  final String id;

  /// Tên hiển thị. Hai gói có thể trùng tên giọng.
  final String name;
  final VoicePack pack;

  /// Chỉ số giọng (`sid`) trong `voices.bin` của gói.
  final int speaker;
  final Accent accent;
  final VoiceGender gender;
}

/// Giọng engine đọc được. Mười giọng Kokoro chọn ở US-01 (`docs/spike-tts.md`);
/// Kitten chỉ có giọng Mỹ, tên lấy từ `config.json` của kitten-tts-nano-0.8-int8.
const ttsVoices = [
  TtsVoice(
    'af_heart',
    'Heart',
    VoicePack.standard,
    3,
    Accent.us,
    VoiceGender.female,
  ),
  TtsVoice(
    'af_bella',
    'Bella',
    VoicePack.standard,
    2,
    Accent.us,
    VoiceGender.female,
  ),
  TtsVoice(
    'af_sarah',
    'Sarah',
    VoicePack.standard,
    9,
    Accent.us,
    VoiceGender.female,
  ),
  TtsVoice(
    'am_michael',
    'Michael',
    VoicePack.standard,
    16,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'am_fenrir',
    'Fenrir',
    VoicePack.standard,
    14,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'am_puck',
    'Puck',
    VoicePack.standard,
    18,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'bf_emma',
    'Emma',
    VoicePack.standard,
    21,
    Accent.uk,
    VoiceGender.female,
  ),
  TtsVoice(
    'bf_isabella',
    'Isabella',
    VoicePack.standard,
    22,
    Accent.uk,
    VoiceGender.female,
  ),
  TtsVoice(
    'bm_george',
    'George',
    VoicePack.standard,
    26,
    Accent.uk,
    VoiceGender.male,
  ),
  TtsVoice(
    'bm_fable',
    'Fable',
    VoicePack.standard,
    25,
    Accent.uk,
    VoiceGender.male,
  ),
  TtsVoice(
    'expr-voice-2-m',
    'Jasper',
    VoicePack.light,
    0,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'expr-voice-2-f',
    'Bella',
    VoicePack.light,
    1,
    Accent.us,
    VoiceGender.female,
  ),
  TtsVoice(
    'expr-voice-3-m',
    'Bruno',
    VoicePack.light,
    2,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'expr-voice-3-f',
    'Luna',
    VoicePack.light,
    3,
    Accent.us,
    VoiceGender.female,
  ),
  TtsVoice(
    'expr-voice-4-m',
    'Hugo',
    VoicePack.light,
    4,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'expr-voice-4-f',
    'Rosie',
    VoicePack.light,
    5,
    Accent.us,
    VoiceGender.female,
  ),
  TtsVoice(
    'expr-voice-5-m',
    'Leo',
    VoicePack.light,
    6,
    Accent.us,
    VoiceGender.male,
  ),
  TtsVoice(
    'expr-voice-5-f',
    'Kiki',
    VoicePack.light,
    7,
    Accent.us,
    VoiceGender.female,
  ),
];

TtsVoice? findTtsVoice(String id) =>
    ttsVoices.where((voice) => voice.id == id).firstOrNull;

/// Giọng của [pack] thật sự đọc cho từng giọng đã gán trong một bài. Đây là chỗ
/// duy nhất quy đổi giọng: giọng đã gán không bao giờ bị ghi đè, còn khoá cache
/// phải dùng giọng trả về ở đây.
///
/// Giọng thuộc [pack] giữ nguyên. Giọng gói khác được thay theo thứ tự ưu tiên:
/// cùng giới tính, chưa ai trong bài dùng, cùng accent. Truyền đủ [voiceIds] của
/// cả bài; thứ tự không ảnh hưởng kết quả. Giọng không biết thì bỏ qua.
Map<String, TtsVoice> equivalentVoices(
  Iterable<String> voiceIds,
  VoicePack pack,
) {
  final ids = voiceIds.toSet();
  final assigned = ttsVoices.where((voice) => ids.contains(voice.id));
  final candidates = ttsVoices.where((voice) => voice.pack == pack);
  final result = {
    for (final voice in assigned)
      if (voice.pack == pack) voice.id: voice,
  };
  for (final old in assigned.where((voice) => voice.pack != pack)) {
    int score(TtsVoice voice) =>
        (voice.gender == old.gender ? 4 : 0) +
        (result.containsValue(voice) ? 0 : 2) +
        (voice.accent == old.accent ? 1 : 0);
    // Bằng điểm thì giữ giọng đứng trước.
    result[old.id] = candidates.reduce((a, b) => score(b) > score(a) ? b : a);
  }
  return result;
}

/// Bộ lọc danh sách giọng; `null` là không lọc theo tiêu chí đó.
class VoiceFilter {
  const VoiceFilter({this.accent, this.gender});

  final Accent? accent;
  final VoiceGender? gender;

  bool get isEmpty => accent == null && gender == null;

  bool matches(TtsVoice voice) =>
      (accent == null || voice.accent == accent) &&
      (gender == null || voice.gender == gender);

  /// Chọn [value], hoặc bỏ chọn nếu đang chọn nó.
  VoiceFilter toggleAccent(Accent value) =>
      VoiceFilter(accent: accent == value ? null : value, gender: gender);

  VoiceFilter toggleGender(VoiceGender value) =>
      VoiceFilter(accent: accent, gender: gender == value ? null : value);
}
