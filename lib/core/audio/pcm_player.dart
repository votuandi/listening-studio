import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../tts/tts_backend.dart';
import 'playback_turn.dart';
import 'wav.dart';

/// Trình phát đã đóng nên không phát được nữa.
class PcmPlayerClosedException implements Exception {
  const PcmPlayerClosedException();
}

/// Phát âm thanh của một câu.
abstract interface class PcmPlayer {
  /// Thay câu đang phát. Trả về true khi phát hết, false khi bị thay, bị dừng
  /// hoặc bị cuộc gọi, app khác ngắt; ném [Exception] khi không phát được, kể cả
  /// khi trình phát đã đóng.
  Future<bool> play(PcmAudio audio);

  /// Dừng câu đang phát hoặc đang nạp.
  Future<void> stop();

  /// Đang thật sự phát, không tính lúc nạp tệp hoặc đã phát hết.
  bool get isPlaying;

  /// Vị trí trong câu hiện tại.
  Duration get position;
  Future<void> dispose();
}

class _JustAudioPcmPlayer implements PcmPlayer {
  /// Tạo ở lần phát đầu tiên, để mở màn soạn bài không tốn một trình phát.
  AudioPlayer? _created;
  AudioPlayer get _player => _created ??= AudioPlayer();
  Directory? _directory;

  /// Tăng mỗi lần phát, để câu ghi tệp xong muộn không chen vào câu mới.
  int _turn = 0;
  bool _disposed = false;

  @override
  bool get isPlaying =>
      _created != null &&
      _player.playing &&
      _player.processingState == ProcessingState.ready;

  @override
  Duration get position => _created?.position ?? Duration.zero;

  @override
  Future<bool> play(PcmAudio audio) async {
    if (_disposed) throw const PcmPlayerClosedException();
    final turn = ++_turn;
    await _player.pause();
    final directory = _directory ??= (await getTemporaryDirectory())
        .createTempSync('pcm_player');
    final file = File(p.join(directory.path, '$turn.wav'));
    final samples = audio.samples;
    await Isolate.run(
      () => file.writeAsBytesSync(encodeWav16(samples, PcmAudio.sampleRate)),
    );
    try {
      if (_disposed) throw const PcmPlayerClosedException();
      if (turn != _turn) return false;
      try {
        await _player.setFilePath(file.path);
      } on PlayerInterruptedException {
        // Câu mới hơn đã thay câu này lúc đang nạp.
        if (turn != _turn) return false;
        rethrow;
      }
      if (turn != _turn) return false;
      await playbackTurn.take(stop);
      if (turn != _turn) return false;
      await _player.play();
      if (turn != _turn) return false;
      // Hết câu thì `playing` vẫn là true, bị ngắt thì không.
      if (_player.playing) return true;
      // Không để hệ điều hành tự phát tiếp khi cuộc gọi kết thúc.
      await _player.stop();
      return false;
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    if (!_disposed) await _created?.pause();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _created?.dispose();
    final directory = _directory;
    if (directory != null && directory.existsSync()) {
      directory.deleteSync(recursive: true);
    }
  }
}

/// Màn hình phải `ref.watch` để giữ trình phát sống; chỉ `ref.read` thì nó bị
/// đóng ngay.
final pcmPlayerProvider = Provider.autoDispose<PcmPlayer>((ref) {
  final player = _JustAudioPcmPlayer();
  ref.onDispose(player.dispose);
  return player;
});
