import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';

Map<String, String> _ids(Iterable<String> voiceIds, VoicePack pack) =>
    equivalentVoices(
      voiceIds,
      pack,
    ).map((assigned, voice) => MapEntry(assigned, voice.id));

void main() {
  test('giữ giới tính và accent khi gói mới có', () {
    final result = _ids([
      'expr-voice-2-f',
      'expr-voice-2-m',
    ], VoicePack.standard);
    expect(result, {
      'expr-voice-2-f': 'af_heart',
      'expr-voice-2-m': 'am_michael',
    });
  });

  test('gói Nhẹ không có giọng Anh-Anh: vẫn giữ giới tính', () {
    final result = _ids(['bf_emma', 'bm_george'], VoicePack.light);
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
              final result = _ids(group, to);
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
    expect(_ids(['af_heart', 'expr-voice-2-f'], VoicePack.standard), {
      'af_heart': 'af_heart',
      'expr-voice-2-f': 'af_bella',
    });
  });

  test('giọng không biết thì bỏ qua', () {
    expect(_ids(['la', 'af_heart'], VoicePack.standard), {
      'af_heart': 'af_heart',
    });
  });

  test('đổi thứ tự nhân vật không đổi giọng của ai', () {
    final voices = ['bm_george', 'am_puck', 'bf_emma', 'af_bella'];
    expect(
      _ids(voices.reversed, VoicePack.light),
      _ids(voices, VoicePack.light),
    );
  });
}
