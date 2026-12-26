import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:text_prep/text_prep.dart' show readsDifferently;

import '../../core/models/voice_pack_status.dart';
import '../../core/tts/tts_voices.dart';
import '../../core/tts/voice_assignment.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/repositories/project_repository.dart';
import '../../data/repositories/voice_repository.dart' show VoiceCast;
import '../../domain/character.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../../domain/segment.dart';
import '../../domain/voice_pack.dart';
import 'dialogue_controller.dart';

/// Một người đọc của bài: nhân vật, hoặc người đọc duy nhất của đoạn văn.
class Reader {
  const Reader({
    required this.characterId,
    required this.name,
    required this.colorIndex,
    required this.assigned,
    required this.spoken,
    required this.speed,
    required this.firstLine,
    required this.isStale,
  });

  /// Null với đoạn văn, khi đó [name] cũng null.
  final int? characterId;
  final String? name;
  final int colorIndex;

  /// Giọng giáo viên hoặc app đã gán.
  final TtsVoice? assigned;

  /// Giọng thật sự đọc với gói đang dùng. Khác [assigned] khi giọng đó thuộc
  /// gói khác.
  final TtsVoice? spoken;

  /// Tốc độ đọc tính bằng phần trăm, đã gồm phần riêng của nhân vật.
  final int speed;

  /// Câu đầu tiên của người này, để nghe thử. Null khi chưa có câu nào.
  final String? firstLine;

  /// Có lượt cần tạo lại âm thanh.
  final bool isStale;
}

class ProjectVoices {
  const ProjectVoices(this.project, this.pack, this.tuning, this.readers);

  final Project project;

  /// Gói đang dùng, null khi máy chưa có gói nào.
  final VoicePack? pack;
  final LessonTuning tuning;
  final List<Reader> readers;

  /// Số nhân vật, 0 với đoạn văn.
  int get characterCount =>
      project.type == ProjectType.passage ? 0 : readers.length;

  /// Giọng người dẫn nếu giáo viên chọn [voiceId], null thì app chọn.
  TtsVoice announcer(String? voiceId) => announcerVoice(
    voiceId,
    [for (final reader in readers) ?reader.spoken],
    project.accent,
    assignmentPack(pack),
  );
}

/// Máy chưa có gói nào thì gán sẵn giọng của gói Chuẩn, có gói khác thì quy đổi
/// lúc đọc.
VoicePack assignmentPack(VoicePack? active) => active ?? VoicePack.standard;

final projectProvider = StreamProvider.autoDispose.family<Project?, int>(
  (ref, id) => ref.watch(projectRepositoryProvider).watchById(id),
  retry: (_, _) => null,
);

/// Bài nghe đã tạo, mới hay cũ. Chưa có thì không lượt nào "cần tạo lại".
/// `positionMs` ở đây có thể cũ: đang nghe thì nó đổi liên tục, không ai ở màn
/// soạn cần tới.
final projectAudioProvider = StreamProvider.autoDispose
    .family<ProjectAudioRow?, int>(
      (ref, id) => ref
          .watch(projectAudioRepositoryProvider)
          .watch(id)
          .distinct(
            (a, b) => a?.copyWith(positionMs: 0) == b?.copyWith(positionMs: 0),
          ),
      retry: (_, _) => null,
    );

/// Nhịp đọc của bài và tốc độ riêng của từng nhân vật. Null khi chưa đọc xong.
final lessonTuningProvider = Provider.autoDispose.family<LessonTuning?, int>((
  ref,
  id,
) {
  final project = ref.watch(projectProvider(id)).value;
  final cast = ref.watch(projectCharactersProvider(id)).value;
  if (project == null || cast == null) return null;
  return LessonTuning(project.settings, {
    for (final character in cast) character.id: character.speedOffset,
  });
});

/// Lượt nào phải đọc lại nếu bài có nhịp đọc [tuning]. Chưa có bài nghe thì
/// không lượt nào.
bool Function(Segment turn) rereadCheck(
  ProjectAudioRow? audio,
  LessonTuning tuning,
) {
  if (audio == null) return (_) => false;
  final rendered = audio.settings.tags;
  return (turn) =>
      turn.needsReading(tuning.speedOf(turn.characterId)) ||
      readsDifferently(turn.content, rendered, tuning.settings.tags);
}

/// Tình trạng của [audio] nếu bài có nhịp đọc [tuning].
AudioStatus lessonAudioStatus(
  ProjectAudioRow? audio,
  Project project,
  List<Character> characters,
  List<Segment> turns,
  LessonTuning tuning,
  VoicePack? pack,
) {
  if (audio == null) return AudioStatus.notCreated;
  final rendered = audio.settings;
  final settings = resolveSettings(
    tuning.settings,
    cast: voiceCastOf(project, characters),
    accent: project.accent,
    pack: audio.pack,
  );
  return audioStatusOf(
    isStale: audio.isStale,
    modelId: audio.modelId,
    activeModelId: pack?.modelId,
    readingChanged:
        settings.needsAnnouncing(rendered, audio.reread) ||
        turns.any(
          (t) =>
              t.dictionaryStale ||
              t.hasOtherSpeed(tuning.speedOf(t.characterId)) ||
              readsDifferently(t.content, rendered.tags, settings.tags),
        ),
    layoutChanged: !settings.hasSameLayout(rendered),
  );
}

/// Giọng đã gán của mọi người đọc trong [project].
VoiceCast voiceCastOf(Project project, List<Character> characters) => {
  if (project.type == ProjectType.passage)
    null: project.voiceId
  else
    for (final character in characters) character.id: character.voiceId,
};

/// Tình trạng âm thanh của bài, như nhãn trên thẻ ở Thư viện.
final projectAudioStatusProvider = Provider.autoDispose
    .family<AudioStatus, int>((ref, id) {
      final project = ref.watch(projectProvider(id)).value;
      final characters = ref.watch(projectCharactersProvider(id)).value;
      final turns = ref.watch(projectTurnsProvider(id)).value;
      final tuning = ref.watch(lessonTuningProvider(id));
      if (project == null ||
          characters == null ||
          turns == null ||
          tuning == null) {
        return AudioStatus.notCreated;
      }
      return lessonAudioStatus(
        ref.watch(projectAudioProvider(id)).value,
        project,
        characters,
        turns,
        tuning,
        ref.watch(activeVoicePackProvider),
      );
    });

/// Giọng của mọi người đọc trong bài.
final projectVoicesProvider = Provider.autoDispose
    .family<AsyncValue<ProjectVoices>, int>((ref, id) {
      final project = ref.watch(projectProvider(id));
      final characters = ref.watch(projectCharactersProvider(id));
      final segments = ref.watch(projectTurnsProvider(id));
      final pack = ref.watch(activeVoicePackProvider);
      final audio = ref.watch(projectAudioProvider(id)).value;
      final tuning = ref.watch(lessonTuningProvider(id));
      for (final value in [project, characters, segments]) {
        if (value case AsyncError(:final error, :final stackTrace)) {
          return AsyncError(error, stackTrace);
        }
      }
      final (item, cast, turns) = (
        project.value,
        characters.value,
        segments.value,
      );
      if (item == null || cast == null || turns == null || tuning == null) {
        return const AsyncLoading();
      }
      final mustRead = rereadCheck(audio, tuning);
      final people = switch (item.type) {
        ProjectType.passage => [
          (id: null, name: null, colorIndex: 0, voiceId: item.voiceId),
        ],
        ProjectType.dialogue => [
          for (final c in cast)
            (
              id: c.id,
              name: c.name,
              colorIndex: c.colorIndex,
              voiceId: c.voiceId,
            ),
        ],
      };
      final spoken = spokenVoices({
        for (final person in people) person.id: person.voiceId,
      }, assignmentPack(pack));
      return AsyncData(
        ProjectVoices(item, pack, tuning, [
          for (final (:id, :name, :colorIndex, :voiceId) in people)
            Reader(
              characterId: id,
              name: name,
              colorIndex: colorIndex,
              assigned: voiceId == null ? null : findTtsVoice(voiceId),
              spoken: spoken[id],
              speed: tuning.speedOf(id),
              firstLine: firstSentence([
                for (final turn in turns)
                  if (turn.characterId == id) turn.content,
              ]),
              isStale: turns.any((t) => t.characterId == id && mustRead(t)),
            ),
        ]),
      );
    });

/// Chờ [projectVoicesProvider] đọc xong: vừa mở bài đã bấm mở bảng thì dữ liệu
/// còn đang đọc. Null khi không đọc được.
Future<ProjectVoices?> loadProjectVoices(
  ProviderContainer container,
  int projectId,
) async {
  final ready = Completer<ProjectVoices>();
  final subscription = container.listen(projectVoicesProvider(projectId), (
    _,
    voices,
  ) {
    if (ready.isCompleted) return;
    if (voices case AsyncData(:final value)) ready.complete(value);
    if (voices case AsyncError(:final error)) ready.completeError(error);
  }, fireImmediately: true);
  try {
    return await ready.future.timeout(const Duration(seconds: 5));
  } on Object {
    return null;
  } finally {
    subscription.close();
  }
}

/// Gán giọng cho người chưa có, lúc mở bài và mỗi khi có thêm nhân vật. Nhờ vậy
/// bài mới, bài import và bài cũ đi chung một đường.
final assignMissingVoicesProvider = Provider.autoDispose.family<void, int>((
  ref,
  projectId,
) {
  Future<void> assign() async {
    try {
      await ref
          .read(voiceRepositoryProvider)
          .assignMissing(
            projectId,
            assignmentPack(ref.read(activeVoicePackProvider)),
          );
    } on Exception {
      // Không ảnh hưởng việc soạn bài; lần mở sau gán lại.
    }
  }

  unawaited(assign());
  // Nghe cả bài chứ không chỉ nhân vật, để bảng gán giọng mở ra là có dữ liệu.
  ref.listen(projectVoicesProvider(projectId), (_, voices) {
    if (voices.value?.readers.any((r) => r.assigned == null) ?? false) {
      unawaited(assign());
    }
  });
});
