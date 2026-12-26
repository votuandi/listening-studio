import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/core/tts/voice_assignment.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';

void main() {
  const standard = VoicePack.standard;
  const light = VoicePack.light;

  Map<int, String?> cast(List<String?> ids) => ids.asMap();
  List<String> assign(
    List<String?> ids,
    ProjectAccent accent, {
    VoicePack pack = standard,
    bool reassign = false,
  }) {
    final result = assignVoices(cast(ids), accent, pack, reassign: reassign);
    return [for (var i = 0; i < ids.length; i++) result[i]!];
  }

  String kind(String id) {
    final voice = findTtsVoice(id)!;
    return '${voice.gender.name[0]}-${voice.accent.name}';
  }

  test('bài mới: xen kẽ nữ nam, cùng vùng với bài, không trùng', () {
    const none = <String?>[null, null, null, null];
    expect(assign(none, ProjectAccent.uk), [
      'bf_emma', 'bm_george', 'bf_isabella', 'bm_fable', //
    ]);
    expect(assign(none, ProjectAccent.us), [
      'af_heart', 'am_michael', 'af_bella', 'am_fenrir', //
    ]);
    expect(assign(none, ProjectAccent.mixed).map(kind), [
      'f-us', 'm-uk', 'f-uk', 'm-us', //
    ]);
    // Gói Nhẹ không có giọng Anh: vẫn xen kẽ và không trùng.
    final voices = assign(none, ProjectAccent.uk, pack: light);
    expect(voices.map(kind), ['f-us', 'm-us', 'f-us', 'm-us']);
    expect(voices.toSet(), hasLength(4));
  });

  test('người thêm sau: giữ giọng cũ, bù giới tính đang ít hơn', () {
    expect(
      assign(['am_puck', 'bm_george', null], ProjectAccent.us),
      ['am_puck', 'bm_george', 'af_heart'], //
    );
    expect(
      assign([null, 'af_heart'], ProjectAccent.us),
      ['am_michael', 'af_heart'], //
    );
  });

  test('giọng không còn trong app hoặc trùng người trước thì gán lại', () {
    expect(
      assign(['bf_emma', 'bf_emma', 'gone'], ProjectAccent.uk),
      ['bf_emma', 'bm_george', 'bf_isabella'], //
    );
  });

  test('gán thêm khi người cũ thuộc gói khác: không trùng giọng đang đọc', () {
    final voices = assign(
      ['bf_emma', null, null],
      ProjectAccent.us,
      pack: light,
    );
    expect(voices.first, 'bf_emma');
    final spoken = spokenVoices(cast(voices), light);
    expect(spoken.values.toSet(), hasLength(3));
    expect([spoken[1]!.id, spoken[2]!.id], voices.skip(1));
  });

  test('đổi vùng cả bài: giữ giới tính, đổi đi đổi về ra giọng cũ', () {
    const us = ['af_heart', 'am_michael', 'af_bella'];
    final uk = assign(us, ProjectAccent.uk, reassign: true);
    expect(uk, ['bf_emma', 'bm_george', 'bf_isabella']);
    expect(assign(uk, ProjectAccent.us, reassign: true), us);
    // Người đã đúng vùng thì không đổi, và không bị người khác lấy mất giọng.
    expect(
      assign(['af_heart', 'bf_emma'], ProjectAccent.uk, reassign: true),
      ['bf_isabella', 'bf_emma'], //
    );
  });

  test('hết giọng cùng giới của vùng mới: giữ giọng cũ, không trùng', () {
    expect(
      assign(
        ['af_heart', 'af_bella', 'af_sarah'],
        ProjectAccent.uk,
        reassign: true,
      ),
      ['bf_emma', 'bf_isabella', 'af_sarah'],
    );
    expect(
      assign(['bf_emma'], ProjectAccent.uk, pack: light, reassign: true),
      ['bf_emma'], //
    );
  });

  test('Trộn: có cả hai vùng; đang trộn sẵn thì giữ nguyên', () {
    final mixed = assign(
      ['bf_emma', 'bm_george'],
      ProjectAccent.mixed,
      reassign: true,
    );
    expect(mixed.map(kind).toSet(), {'f-us', 'm-uk'});
    expect(assign(mixed, ProjectAccent.mixed, reassign: true), mixed);
    // Một người đọc thì không có gì để trộn.
    expect(
      assign(['bf_emma'], ProjectAccent.mixed, reassign: true),
      ['bf_emma'], //
    );
  });

  test('đổi vùng ở gói khác: giữ giọng đang nghe nếu nó đã đúng vùng', () {
    final before = spokenVoices(cast(['bf_isabella', 'bm_fable']), light);
    expect(
      assign(
        ['bf_isabella', 'bm_fable'],
        ProjectAccent.us,
        pack: light,
        reassign: true,
      ),
      [before[0]!.id, before[1]!.id],
    );
  });

  test('mọi nhóm 1–4 người, mọi vùng, mọi gói: không bao giờ trùng giọng, đổi '
      'vùng giữ giới tính', () {
    final ids = [null, for (final voice in ttsVoices) voice.id];
    var seed = 7;
    int next(int max) =>
        (seed = (seed * 1103515245 + 12345) & 0x3fffffff) % max;
    for (var i = 0; i < 3000; i++) {
      final old = [for (var n = next(4); n >= 0; n--) ids[next(ids.length)]];
      final accent = ProjectAccent.values[next(3)];
      final pack = VoicePack.values[next(2)];
      final ready = assign(old, accent, pack: pack);
      final changed = assign(ready, accent, pack: pack, reassign: true);
      for (final voices in [ready, changed]) {
        expect(voices.toSet(), hasLength(old.length), reason: '$old $accent');
        for (final speaking in VoicePack.values) {
          expect(
            spokenVoices(cast(voices), speaking).values.toSet(),
            hasLength(old.length),
            reason: '$old $accent $pack $speaking',
          );
        }
      }
      expect(
        [for (final id in changed) findTtsVoice(id)!.gender],
        [for (final id in ready) findTtsVoice(id)!.gender],
        reason: '$ready $accent $pack',
      );
    }
  });

  test('câu nghe thử: câu đầu tiên có chữ để đọc', () {
    expect(
      firstSentence(['', '... —', "Hello. I'd like a room."]),
      'Hello.', //
    );
    expect(firstSentence(['', '\n']), isNull);
    final long = 'word ' * 200;
    expect(firstSentence([long])!.length, lessThanOrEqualTo(400));
  });

  group('giọng người dẫn', () {
    List<TtsVoice> voices(List<String> ids) => [
      for (final id in ids) findTtsVoice(id)!,
    ];

    test('app tự chọn: thuộc gói đang dùng, theo vùng của bài, không trùng '
        'nhân vật', () {
      final four = voices(['bf_emma', 'bm_george', 'bf_isabella', 'bm_fable']);
      for (final pack in VoicePack.values) {
        for (final accent in ProjectAccent.values) {
          for (var count = 0; count <= 4; count++) {
            final cast = spokenVoices({
              for (final voice in four.take(count)) voice.id: voice.id,
            }, pack).values;
            final voice = announcerVoice(null, cast, accent, pack);
            expect(voice.pack, pack);
            expect(cast, isNot(contains(voice)));
          }
        }
      }
      expect(
        announcerVoice(null, const [], ProjectAccent.uk, standard).accent,
        Accent.uk,
      );
    });

    test('giọng đã chọn được giữ; gói khác hoặc nhân vật đang dùng thì lấy '
        'giọng gần nhất còn trống', () {
      TtsVoice pick(List<String> cast, VoicePack pack) =>
          announcerVoice('bm_george', voices(cast), ProjectAccent.us, pack);
      expect(pick(['bf_emma'], standard).id, 'bm_george');
      final other = pick(['bm_george'], standard);
      expect(kind(other.id), 'm-uk');
      expect(other.id, isNot('bm_george'));
      final small = pick([], light);
      expect((small.pack, small.gender), (light, VoiceGender.male));
      expect(small, equivalentVoices(['bm_george'], light)['bm_george']);
    });
  });
}
