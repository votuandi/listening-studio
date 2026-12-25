import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../models/voice_pack_status.dart';
import 'tts_voices.dart';

/// Giọng đang đọc cho từng nhân vật (theo id) của một bài, theo gói mặc định.
/// Khác `Character.voiceId` khi giọng đã gán thuộc gói khác. Không có nhân vật
/// chưa gán giọng; rỗng khi máy chưa có gói nào.
final spokenVoicesProvider = StreamProvider.autoDispose
    .family<Map<int, TtsVoice>, int>((ref, projectId) {
      final pack = ref.watch(activeVoicePackProvider);
      if (pack == null) return Stream.value(const {});
      return ref
          .watch(characterRepositoryProvider)
          .watchByProject(projectId)
          .map((characters) {
            final voices = equivalentVoices([
              for (final character in characters) ?character.voiceId,
            ], pack);
            return {
              for (final character in characters)
                character.id: ?voices[character.voiceId],
            };
          });
    });
