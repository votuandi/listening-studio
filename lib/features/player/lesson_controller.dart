import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/render/project_audio_store.dart';
import '../../data/providers.dart';

/// Bài nghe đã tạo. Mọi mốc thời gian lấy từ [timeline].
typedef Lesson = ({String wavPath, Timeline timeline});

/// Bài nghe của một bài soạn; null khi chưa tạo hoặc tệp đã mất.
final lessonProvider = FutureProvider.autoDispose.family<Lesson?, int>((
  ref,
  projectId,
) async {
  final audio = await ref.watch(projectAudioRepositoryProvider).find(projectId);
  if (audio == null) return null;
  final store = await ref.watch(projectAudioStoreProvider.future);
  final timeline = await store.readTimeline(audio.directory);
  if (timeline == null) return null;
  return (wavPath: store.wavPath(audio.directory), timeline: timeline);
}, retry: (_, _) => null);
