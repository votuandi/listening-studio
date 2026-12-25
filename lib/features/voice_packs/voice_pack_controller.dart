import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/asset_player.dart';
import '../../domain/voice_pack.dart';

/// Gói đang phát câu mẫu, `null` khi im lặng.
class SamplePlayback extends Notifier<VoicePack?> {
  /// Tăng mỗi lần bấm, để lần phát cũ kết thúc muộn không xoá trạng thái mới.
  int _turn = 0;

  @override
  VoicePack? build() {
    // Giữ trình phát sống bằng đúng thời gian màn hình mở.
    _prepare(ref.watch(assetPlayerProvider));
    return null;
  }

  Future<void> _prepare(AssetPlayer player) async {
    try {
      await player.prepare(VoicePack.standard.sampleAsset);
    } on Exception {
      // Bấm nghe sẽ nạp lại và báo lỗi nếu vẫn hỏng.
    }
  }

  /// Phát câu mẫu của [pack], hoặc dừng nếu đang phát chính nó. Trả về `false`
  /// khi không phát được.
  Future<bool> toggle(VoicePack pack) async {
    final player = ref.read(assetPlayerProvider);
    final turn = ++_turn;
    final stopping = state == pack;
    state = stopping ? null : pack;
    var ok = true;
    try {
      await (stopping ? player.stop() : player.play(pack.sampleAsset));
    } on Exception {
      // Lỗi của lần bấm đã bị thay thế là do chính app ngắt nó.
      ok = !ref.mounted || turn != _turn;
    }
    if (ref.mounted && turn == _turn) state = null;
    return ok;
  }
}

final samplePlaybackProvider =
    NotifierProvider.autoDispose<SamplePlayback, VoicePack?>(
      SamplePlayback.new,
    );
