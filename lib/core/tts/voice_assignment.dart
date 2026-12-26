import 'package:text_prep/text_prep.dart' show countTagProblems;

import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../domain/reading_time.dart';
import '../../domain/voice_pack.dart';
import 'tts_voices.dart';

/// Giọng thật sự đọc cho từng người trong [cast] (người → giọng đã gán) khi
/// dùng [pack]. Không có người chưa gán giọng. Xem [equivalentVoices].
Map<K, TtsVoice> spokenVoices<K>(Map<K, String?> cast, VoicePack pack) {
  final voices = equivalentVoices(cast.values.nonNulls, pack);
  return {
    for (final MapEntry(:key, :value) in cast.entries) key: ?voices[value],
  };
}

/// Gán giọng của [pack] cho [cast], không bao giờ để hai người trùng giọng.
///
/// Mặc định chỉ gán cho người chưa có giọng, có giọng app không còn, hoặc trùng
/// với người đứng trước: xen kẽ nữ nam và theo [accent] của bài. Có [reassign]
/// thì đổi cả bài sang [accent]: ai chưa đúng vùng thì nhận giọng cùng giới của
/// vùng đó; hết giọng như vậy thì giữ giọng cũ.
Map<K, String> assignVoices<K>(
  Map<K, String?> cast,
  ProjectAccent accent,
  VoicePack pack, {
  bool reassign = false,
}) {
  final voices = <K, String>{};
  for (final MapEntry(:key, value: id) in cast.entries) {
    if (id == null || findTtsVoice(id) == null) continue;
    if (!voices.containsValue(id)) voices[key] = id;
  }
  for (final key in cast.keys) {
    final old = switch (voices[key]) {
      final id? => findTtsVoice(id),
      null => null,
    };
    if (old != null && !reassign) continue;
    final others = [
      for (final MapEntry(key: other, value: id) in voices.entries)
        if (other != key) findTtsVoice(id)!,
    ];
    final gender = old?.gender ?? _rarerGender(others);
    final target = accent.only ?? _rarerAccent(others, gender, old?.accent);
    if (old?.accent == target) continue;

    final current = spokenVoices(voices, pack)[key];
    final taken = spokenVoices({...voices}..remove(key), pack).values;
    final rank = old == null ? 0 : _rank(old);
    int score(TtsVoice voice) =>
        (voice.gender == gender ? 8 : 0) +
        (voice.accent == target ? 4 : 0) +
        (voice == current ? 2 : 0) +
        // Cùng thứ tự trong nhóm, để đổi vùng rồi đổi lại ra đúng giọng cũ.
        (_rank(voice) == rank ? 1 : 0);
    // Mỗi giới có ít nhất bốn giọng nên luôn còn giọng cùng giới cho bốn người.
    final best = ttsVoices
        .where((voice) => voice.pack == pack && !taken.contains(voice))
        .reduce((a, b) => score(b) > score(a) ? b : a);
    if (old != null && best.accent != target) continue;
    voices[key] = best.id;
  }
  // Theo thứ tự của bài.
  return {for (final key in cast.keys) key: voices[key]!};
}

/// Giọng đọc câu dẫn với [pack]: giọng giáo viên đã chọn, hoặc giọng gần nhất
/// với nó khi giọng đó thuộc gói khác hay đang có nhân vật dùng. Chưa chọn thì
/// app chọn theo [accent] của bài. Các giọng trong [cast] không bao giờ đổi vì
/// người dẫn.
TtsVoice announcerVoice(
  String? chosenId,
  Iterable<TtsVoice> cast,
  ProjectAccent accent,
  VoicePack pack,
) {
  final others = [...cast];
  final chosen = chosenId == null ? null : findTtsVoice(chosenId);
  final gender = chosen?.gender ?? _rarerGender(others);
  final target =
      chosen?.accent ?? accent.only ?? _rarerAccent(others, gender, null);
  int score(TtsVoice voice) =>
      (others.contains(voice) ? 0 : 8) +
      (voice == chosen ? 4 : 0) +
      (voice.gender == gender ? 2 : 0) +
      (voice.accent == target ? 1 : 0);
  return ttsVoices
      .where((voice) => voice.pack == pack)
      .reduce((a, b) => score(b) > score(a) ? b : a);
}

/// Bản chốt của [settings] cho bài có các giọng đã gán [cast] (null là người đọc
/// của đoạn văn), xem [LessonSettings.resolve].
LessonSettings resolveSettings(
  LessonSettings settings, {
  required Map<int?, String?> cast,
  required ProjectAccent accent,
  required VoicePack pack,
}) => !settings.exam.enabled
    ? settings.resolve(0)
    : settings.resolve(
        characterCountOf(cast),
        announcerId: announcerVoice(
          settings.exam.voiceId,
          spokenVoices(cast, pack).values,
          accent,
          pack,
        ).id,
      );

/// Số nhân vật của bài, 0 với đoạn văn.
int characterCountOf(Map<int?, String?> cast) =>
    cast.containsKey(null) ? 0 : cast.length;

VoiceGender _rarerGender(List<TtsVoice> others) {
  final females = others.where((v) => v.gender == VoiceGender.female).length;
  return females * 2 <= others.length ? VoiceGender.female : VoiceGender.male;
}

/// Vùng ít người dùng hơn trong bài, rồi trong những người cùng [gender]; vẫn
/// bằng nhau thì giữ [current].
Accent _rarerAccent(
  List<TtsVoice> others,
  VoiceGender gender,
  Accent? current,
) {
  for (final group in [others, others.where((v) => v.gender == gender)]) {
    final uk = group.where((voice) => voice.accent == Accent.uk).length;
    final us = group.length - uk;
    if (uk != us) return uk < us ? Accent.uk : Accent.us;
  }
  return current ?? Accent.us;
}

/// Thứ tự của [voice] trong nhóm cùng gói, giới và vùng.
int _rank(TtsVoice voice) => ttsVoices
    .where(
      (other) =>
          other.pack == voice.pack &&
          other.gender == voice.gender &&
          other.accent == voice.accent,
    )
    .toList()
    .indexOf(voice);

/// Câu đầu tiên có chữ để đọc trong [texts], dùng để nghe thử giọng; null khi
/// chưa có. Còn nguyên tag; câu có tag sai cú pháp thì bỏ qua.
String? firstSentence(Iterable<String> texts) => texts
    .expand(readableSentences)
    .where((sentence) => countTagProblems(sentence) == 0)
    .firstOrNull;
