import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../models/voice_pack_status.dart';
import 'tts_voices.dart';

/// Giữ giọng đã gán trong mọi bài thuộc gói mặc định: khi mở app và mỗi lần gói
/// mặc định đổi, dù do giáo viên chọn, do xoá gói hay do cài gói khác.
final assignedVoicesProvider = Provider<void>((ref) {
  final pack = ref.watch(activeVoicePackProvider);
  if (pack == null) return;
  ref
      .read(characterRepositoryProvider)
      .replaceVoices((voiceIds) => equivalentVoices(voiceIds, pack))
      // Chưa đổi được thì lần mở app sau làm lại.
      .ignore();
});
