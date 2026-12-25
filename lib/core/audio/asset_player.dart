import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Phát file âm thanh ngắn đóng gói trong app.
abstract interface class AssetPlayer {
  /// Phát từ đầu, dừng file đang phát nếu có. Hoàn tất khi phát hết hoặc bị
  /// dừng.
  Future<void> play(String asset);
  Future<void> stop();
  Future<void> dispose();
}

class _JustAudioAssetPlayer implements AssetPlayer {
  final _player = AudioPlayer();

  @override
  Future<void> play(String asset) async {
    await _player.stop();
    await _player.setAsset(asset);
    await _player.play();
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

final assetPlayerProvider = Provider.autoDispose<AssetPlayer>((ref) {
  final player = _JustAudioAssetPlayer();
  ref.onDispose(player.dispose);
  return player;
});
