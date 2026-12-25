import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_cache.dart';
import '../../core/models/voice_pack_status.dart';
import '../../domain/voice_pack.dart';

/// Số byte app đang chiếm trên máy, đo từ đĩa.
typedef StorageUse = ({Map<VoicePack, int> packs, int cache});

final storageUseProvider = FutureProvider.autoDispose<StorageUse>((ref) async {
  // Đo lại khi cài, xoá hay đổi gói, không đo theo từng phần trăm đang tải.
  ref.watch(
    voicePackStatusProvider.select(
      (status) => status is VoicePackDownloading ? null : status,
    ),
  );
  final packs = ref.watch(voicePackDownloadsProvider).sizes();
  final cache = await ref.watch(audioCacheStoreProvider.future);
  return (packs: await packs, cache: await cache.size());
});
