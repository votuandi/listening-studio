import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_cache.dart';
import '../../core/models/voice_pack_status.dart';
import '../../domain/voice_pack.dart';

/// Số byte app đang chiếm trên máy, đo từ đĩa.
typedef StorageUse = ({Map<VoicePack, int> packs, int cache});

final storageUseProvider = FutureProvider.autoDispose<StorageUse>((ref) async {
  final downloads = ref.watch(voicePackDownloadsProvider);
  // Đo lại khi gói trên máy đổi, không đo theo từng phần trăm đang tải.
  ref.watch(
    voicePackStatusProvider.select(
      (_) => [
        for (final pack in VoicePack.values)
          downloads.installedPackage(pack)?.version ?? '',
      ].join('/'),
    ),
  );
  final packs = downloads.sizes();
  final cache = await ref.watch(audioCacheStoreProvider.future);
  return (packs: await packs, cache: await cache.size());
});
