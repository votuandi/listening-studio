import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../tts/tts_backend.dart';
import 'wav.dart';

/// Phát một câu vừa sinh mà không lưu vào cache.
abstract interface class PcmPlayer {
  /// Thay câu đang phát. Hoàn tất khi phát hết hoặc bị thay.
  Future<void> play(PcmAudio audio);
  Future<void> dispose();
}

class _JustAudioPcmPlayer implements PcmPlayer {
  final _player = AudioPlayer();
  Directory? _directory;

  /// Tăng mỗi lần phát, để câu ghi tệp xong muộn không chen vào câu mới.
  int _turn = 0;
  bool _disposed = false;

  @override
  Future<void> play(PcmAudio audio) async {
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
      if (turn != _turn || _disposed) return;
      await _player.setFilePath(file.path);
      if (turn == _turn) await _player.play();
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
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

final pcmPlayerProvider = Provider.autoDispose<PcmPlayer>((ref) {
  final player = _JustAudioPcmPlayer();
  ref.onDispose(player.dispose);
  return player;
});
