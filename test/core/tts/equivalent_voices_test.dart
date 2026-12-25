import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';

void main() {
  test('giữ giới tính và accent khi gói mới có', () {
    final result = equivalentVoices([
      'expr-voice-2-f',
      'expr-voice-2-m',
    ], VoicePack.standard);
    expect(result, {
      'expr-voice-2-f': 'af_heart',
      'expr-voice-2-m': 'am_michael',
    });
  });

  test('gói Nhẹ không có giọng Anh-Anh: vẫn giữ giới tính', () {
    final result = equivalentVoices(['bf_emma', 'bm_george'], VoicePack.light);
    expect(findTtsVoice(result['bf_emma']!)!.gender, VoiceGender.female);
    expect(findTtsVoice(result['bm_george']!)!.gender, VoiceGender.male);
  });

  test('mọi nhóm 4 nhân vật khác giọng vẫn khác giọng, đúng giới tính', () {
    for (final (from, to) in [
      (VoicePack.standard, VoicePack.light),
      (VoicePack.light, VoicePack.standard),
    ]) {
      final ids = [
        for (final voice in ttsVoices)
          if (voice.pack == from) voice.id,
      ];
      for (final a in ids) {
        for (final b in ids) {
          for (final c in ids) {
            for (final d in ids) {
              final group = {a, b, c, d};
              final result = equivalentVoices(group, to);
              expect(result.keys, group);
              expect(result.values.toSet(), hasLength(group.length));
              result.forEach((old, voice) {
                expect(findTtsVoice(voice)!.pack, to);
                expect(findTtsVoice(voice)!.gender, findTtsVoice(old)!.gender);
              });
            }
          }
        }
      }
    }
  });

  test('giọng đã thuộc gói mới giữ nguyên và không bị trùng', () {
    expect(
      equivalentVoices(['af_heart', 'expr-voice-2-f'], VoicePack.standard),
      {'expr-voice-2-f': 'af_bella'},
    );
  });

  test('giọng không biết thì bỏ qua', () {
    expect(equivalentVoices(['la', 'af_heart'], VoicePack.standard), isEmpty);
  });
}
