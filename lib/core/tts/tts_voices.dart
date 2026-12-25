import '../../domain/project.dart';
import '../../domain/voice_pack.dart';

/// Một giọng đọc và vị trí của nó trong model.
class TtsVoice {
  const TtsVoice(this.id, this.pack, this.speaker, this.accent);

  final String id;
  final VoicePack pack;

  /// Chỉ số giọng (`sid`) trong `voices.bin` của gói.
  final int speaker;
  final Accent accent;
}

/// Giọng engine đọc được. Mười giọng Kokoro chọn ở US-01 (`docs/spike-tts.md`);
/// Kitten chỉ có giọng Mỹ. US-09 thêm tên hiển thị.
const ttsVoices = [
  TtsVoice('af_heart', VoicePack.standard, 3, Accent.us),
  TtsVoice('af_bella', VoicePack.standard, 2, Accent.us),
  TtsVoice('af_sarah', VoicePack.standard, 9, Accent.us),
  TtsVoice('am_michael', VoicePack.standard, 16, Accent.us),
  TtsVoice('am_fenrir', VoicePack.standard, 14, Accent.us),
  TtsVoice('am_puck', VoicePack.standard, 18, Accent.us),
  TtsVoice('bf_emma', VoicePack.standard, 21, Accent.uk),
  TtsVoice('bf_isabella', VoicePack.standard, 22, Accent.uk),
  TtsVoice('bm_george', VoicePack.standard, 26, Accent.uk),
  TtsVoice('bm_fable', VoicePack.standard, 25, Accent.uk),
  TtsVoice('expr-voice-2-m', VoicePack.light, 0, Accent.us),
  TtsVoice('expr-voice-2-f', VoicePack.light, 1, Accent.us),
  TtsVoice('expr-voice-3-m', VoicePack.light, 2, Accent.us),
  TtsVoice('expr-voice-3-f', VoicePack.light, 3, Accent.us),
  TtsVoice('expr-voice-4-m', VoicePack.light, 4, Accent.us),
  TtsVoice('expr-voice-4-f', VoicePack.light, 5, Accent.us),
  TtsVoice('expr-voice-5-m', VoicePack.light, 6, Accent.us),
  TtsVoice('expr-voice-5-f', VoicePack.light, 7, Accent.us),
];

TtsVoice? findTtsVoice(String id) =>
    ttsVoices.where((voice) => voice.id == id).firstOrNull;
