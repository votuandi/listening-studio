import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import 'playback_turn.dart';

/// Phát file âm thanh ngắn đóng gói trong app.
abstract interface class AssetPlayer {
  /// Nạp trước để lần [play] đầu tiên phát được ngay.
  Future<void> prepare(String asset);

  /// Phát từ đầu, dừng file đang phát nếu có. Hoàn tất khi phát hết hoặc bị
  /// dừng.
  Future<void> play(String asset);
  Future<void> stop();
  Future<void> dispose();
}

class _JustAudioAssetPlayer implements AssetPlayer {
  final _player = AudioPlayer();
  String? _asset;
  Future<void>? _loading;

  /// Tăng mỗi lần phát hoặc dừng, để file nạp xong muộn không tự phát.
  int _turn = 0;

  /// Dùng chung lượt nạp đang chạy của cùng file: nạp chồng làm just_audio kết
  /// thúc lần phát sớm.
  @override
  Future<void> prepare(String asset) {
    if (_asset == asset) return _loading!;
    _asset = asset;
    return _loading = _load(asset);
  }

  Future<void> _load(String asset) async {
    try {
      await _player.setAsset(asset);
    } on Exception {
      // Để lần bấm sau nạp lại.
      if (_asset == asset) _asset = null;
      rethrow;
    }
  }

  @override
  Future<void> play(String asset) async {
    final turn = ++_turn;
    // `pause` giữ file đã nạp, còn `stop` của just_audio giải phóng bộ giải mã.
    await _player.pause();
    await prepare(asset);
    if (turn != _turn) return;
    await _player.seek(Duration.zero);
    await playbackTurn.take(stop);
    if (turn == _turn) await _player.play();
  }

  @override
  Future<void> stop() {
    _turn++;
    return _player.pause();
  }

  @override
  Future<void> dispose() => _player.dispose();
}

final assetPlayerProvider = Provider.autoDispose<AssetPlayer>((ref) {
  final player = _JustAudioAssetPlayer();
  ref.onDispose(player.dispose);
  return player;
});
