import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../tts/tts_backend.dart';
import 'wav.dart';

/// Trình phát đã đóng nên không phát được nữa.
class PcmPlayerClosedException implements Exception {
  const PcmPlayerClosedException();
}

/// Phát một câu vừa sinh mà không lưu vào cache.
abstract interface class PcmPlayer {
  /// Thay câu đang phát. Hoàn tất khi phát hết hoặc bị thay; ném [Exception]
  /// khi không phát được, kể cả khi trình phát đã đóng.
  Future<void> play(PcmAudio audio);

  /// Dừng câu đang phát hoặc đang nạp.
  Future<void> stop();

  /// Đang thật sự phát, không tính lúc nạp tệp hoặc đã phát hết.
  bool get isPlaying;

  /// Vị trí trong câu hiện tại.
  Duration get position;
  Future<void> dispose();
}

class _JustAudioPcmPlayer implements PcmPlayer {
  final _player = AudioPlayer();
  Directory? _directory;

  /// Tăng mỗi lần phát, để câu ghi tệp xong muộn không chen vào câu mới.
  int _turn = 0;
  bool _disposed = false;

  @override
  bool get isPlaying =>
      _player.playing && _player.processingState == ProcessingState.ready;

  @override
  Duration get position => _player.position;

  @override
  Future<void> play(PcmAudio audio) async {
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
      if (turn != _turn) return;
      try {
        await _player.setFilePath(file.path);
      } on PlayerInterruptedException {
        // Câu mới hơn đã thay câu này lúc đang nạp.
        if (turn != _turn) return;
        rethrow;
      }
      if (turn == _turn) await _player.play();
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    if (!_disposed) await _player.pause();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _player.dispose();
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
