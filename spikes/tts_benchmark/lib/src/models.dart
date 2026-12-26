/// Model TTS đưa vào benchmark. Thuần Dart: app và công cụ trên máy dev dùng chung.
library;

import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'package:text_prep/text_prep.dart' show Accent;

export 'package:text_prep/text_prep.dart' show Accent;

enum ModelFamily { kokoro, kitten }

class TtsModelSpec {
  const TtsModelSpec({
    required this.id,
    required this.label,
    required this.family,
    required this.onnx,
    required this.lexicons,
    required this.voices,
  });

  /// Trùng tên gói trong release `tts-models` của sherpa-onnx.
  final String id;
  final String label;
  final ModelFamily family;
  final String onnx;

  /// Từ điển phát âm theo giọng vùng. sherpa-onnx >= 2.0 bỏ espeak-ng nên từ
  /// không có trong từ điển bị bỏ qua, không được đọc.
  final Map<Accent, String> lexicons;

  /// Giọng dùng cho mẫu thường và mẫu Anh-Anh.
  final Map<Accent, VoiceSpec> voices;

  bool get hasBritishVoice => voices[Accent.uk]!.accent == Accent.uk;

  OfflineTts create(
    String dir, {
    required Accent accent,
    required int threads,
  }) {
    final lexicon = '$dir/${lexicons[accent] ?? lexicons[Accent.us]!}';
    final model = switch (family) {
      ModelFamily.kokoro => OfflineTtsModelConfig(
        kokoro: OfflineTtsKokoroModelConfig(
          model: '$dir/$onnx',
          voices: '$dir/voices.bin',
          tokens: '$dir/tokens.txt',
          lexicon: lexicon,
        ),
        numThreads: threads,
        debug: false,
      ),
      ModelFamily.kitten => OfflineTtsModelConfig(
        kitten: OfflineTtsKittenModelConfig(
          model: '$dir/$onnx',
          voices: '$dir/voices.bin',
          tokens: '$dir/tokens.txt',
          lexicon: lexicon,
        ),
        numThreads: threads,
        debug: false,
      ),
    };
    return OfflineTts(OfflineTtsConfig(model: model));
  }
}

class VoiceSpec {
  const VoiceSpec(this.sid, this.name, this.accent);
  final int sid;
  final String name;
  final Accent accent;
}

const _kittenVoices = {
  Accent.us: VoiceSpec(1, 'expr-voice-2-f', Accent.us),
  // Kitten không có giọng Anh-Anh: mẫu Anh-Anh đọc bằng giọng Mỹ để so sánh.
  Accent.uk: VoiceSpec(0, 'expr-voice-2-m', Accent.us),
};

const benchmarkModels = [
  TtsModelSpec(
    id: 'kokoro-int8-multi-lang-v1_0',
    label: 'Kokoro-82M v1.0 int8',
    family: ModelFamily.kokoro,
    onnx: 'model.int8.onnx',
    lexicons: {Accent.us: 'lexicon-us-en.txt', Accent.uk: 'lexicon-gb-en.txt'},
    voices: {
      Accent.us: VoiceSpec(3, 'af_heart', Accent.us),
      Accent.uk: VoiceSpec(21, 'bf_emma', Accent.uk),
    },
  ),
  TtsModelSpec(
    id: 'kitten-nano-en-v0_8-int8',
    label: 'Kitten nano v0.8 int8',
    family: ModelFamily.kitten,
    onnx: 'model.int8.onnx',
    lexicons: {Accent.us: 'lexicon-en-us.txt'},
    voices: _kittenVoices,
  ),
  TtsModelSpec(
    id: 'kitten-micro-en-v0_8',
    label: 'Kitten micro v0.8',
    family: ModelFamily.kitten,
    onnx: 'model.onnx',
    lexicons: {Accent.us: 'lexicon-en-us.txt'},
    voices: _kittenVoices,
  ),
];
