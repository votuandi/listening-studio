import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Phát một bài nghe từ tệp. US-25 thêm tua, tốc độ và phát nền.
abstract interface class LessonPlayer {
  /// Phát tiếp, hoặc từ đầu khi đã hết bài. Ném [Exception] khi không phát được.
  Future<void> play(String path);
  Future<void> pause();

  /// False khi đang dừng hoặc đã hết bài.
  Stream<bool> get playing;
  Stream<Duration> get position;
  Future<void> dispose();
}

class _JustAudioLessonPlayer implements LessonPlayer {
  final _player = AudioPlayer();
  String? _path;

  @override
  Future<void> play(String path) async {
    if (_path != path) {
      await _player.setFilePath(path);
      _path = path;
    }
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Stream<bool> get playing => _player.playerStateStream
      .map(
        (state) =>
            state.playing && state.processingState != ProcessingState.completed,
      )
      .distinct();

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Future<void> dispose() => _player.dispose();
}

final lessonPlayerProvider = Provider.autoDispose<LessonPlayer>((ref) {
  final player = _JustAudioLessonPlayer();
  ref.onDispose(player.dispose);
  return player;
});
