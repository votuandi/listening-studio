import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/voice_pack.dart';

/// Tình trạng gói giọng trên máy.
sealed class VoicePackStatus {
  const VoicePackStatus();
}

/// Chưa có gói nào và chưa yêu cầu tải.
class VoicePackMissing extends VoicePackStatus {
  const VoicePackMissing();
}

/// Giáo viên đã chọn tải nhưng chưa bắt đầu.
class VoicePackQueued extends VoicePackStatus {
  const VoicePackQueued(this.pack, {required this.wifiOnly});

  final VoicePack pack;
  final bool wifiOnly;
}

class VoicePackDownloading extends VoicePackStatus {
  const VoicePackDownloading(this.pack, this.progress);

  final VoicePack pack;

  /// Từ 0 đến 1.
  final double progress;
}

/// Có ít nhất một gói dùng được.
class VoicePackReady extends VoicePackStatus {
  const VoicePackReady();
}

/// Nơi màn hình gửi yêu cầu tải và đọc tình trạng gói giọng.
///
/// US-06 chỉ ghi nhận yêu cầu. US-07 nối trình tải thật vào đây: bắt đầu tải,
/// phát [VoicePackDownloading], [VoicePackReady] và giữ yêu cầu qua lần mở app.
class VoicePackController extends Notifier<VoicePackStatus> {
  @override
  VoicePackStatus build() => const VoicePackMissing();

  void request(VoicePack pack, {required bool wifiOnly}) =>
      state = VoicePackQueued(pack, wifiOnly: wifiOnly);

  /// Bỏ yêu cầu chưa bắt đầu; gói đang tải hoặc đã có thì giữ nguyên.
  void cancelRequest() {
    if (state is VoicePackQueued) state = const VoicePackMissing();
  }
}

final voicePackStatusProvider =
    NotifierProvider<VoicePackController, VoicePackStatus>(
      VoicePackController.new,
    );
