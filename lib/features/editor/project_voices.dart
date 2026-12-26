import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/voice_pack_status.dart';
import '../../core/tts/tts_voices.dart';
import '../../core/tts/voice_assignment.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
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

  /// Câu đầu tiên của người này, để nghe thử. Null khi chưa có câu nào.
  final String? firstLine;

  /// Có lượt cần tạo lại âm thanh.
  final bool isStale;
}

class ProjectVoices {
  const ProjectVoices(this.project, this.pack, this.readers);

  final Project project;

  /// Gói đang dùng, null khi máy chưa có gói nào.
  final VoicePack? pack;
  final List<Reader> readers;
}

/// Máy chưa có gói nào thì gán sẵn giọng của gói Chuẩn, có gói khác thì quy đổi
/// lúc đọc.
VoicePack assignmentPack(VoicePack? active) => active ?? VoicePack.standard;

final projectProvider = StreamProvider.autoDispose.family<Project?, int>(
  (ref, id) => ref.watch(projectRepositoryProvider).watchById(id),
  retry: (_, _) => null,
);

/// Bài đã có âm thanh, mới hay cũ. Chưa có thì không lượt nào "cần tạo lại".
final hasProjectAudioProvider = StreamProvider.autoDispose.family<bool, int>(
  (ref, id) => ref
      .watch(projectAudioRepositoryProvider)
      .watch(id)
      .map((audio) => audio != null)
      .distinct(),
  retry: (_, _) => null,
);

/// Giọng của mọi người đọc trong bài.
final projectVoicesProvider = Provider.autoDispose
    .family<AsyncValue<ProjectVoices>, int>((ref, id) {
      final project = ref.watch(projectProvider(id));
      final characters = ref.watch(projectCharactersProvider(id));
      final segments = ref.watch(projectTurnsProvider(id));
      final pack = ref.watch(activeVoicePackProvider);
      final hasAudio = ref.watch(hasProjectAudioProvider(id)).value ?? false;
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
      if (item == null || cast == null || turns == null) {
        return const AsyncLoading();
      }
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
        ProjectVoices(item, pack, [
          for (final (:id, :name, :colorIndex, :voiceId) in people)
            Reader(
              characterId: id,
              name: name,
              colorIndex: colorIndex,
              assigned: voiceId == null ? null : findTtsVoice(voiceId),
              spoken: spoken[id],
              firstLine: firstSentence([
                for (final turn in turns)
                  if (turn.characterId == id) turn.content,
              ]),
              isStale:
                  hasAudio &&
                  turns.any((t) => t.characterId == id && t.audioStale),
            ),
        ]),
      );
    });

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
