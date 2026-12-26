import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';

import 'fake_tts_backend.dart';

/// Nghe thử bằng [engine] giả; mỗi trình phát được tạo ra nằm trong [players].
List<Override> previewOverrides(
  FakePreviewEngine engine,
  List<FakePcmPlayer> players,
) => [
  ttsEngineProvider.overrideWithValue(engine),
  // Giữ autoDispose như player thật: không ai theo dõi là bị huỷ.
  pcmPlayerProvider.overrideWith((ref) {
    final player = FakePcmPlayer();
    players.add(player);
    ref.onDispose(player.dispose);
    return player;
  }),
];

/// Engine giả: mỗi câu chờ đến khi test hoàn tất. Huỷ không ngắt câu đang đọc,
/// giống engine thật.
class FakePreviewEngine implements TtsEngine {
  final requests =
      <
        ({String text, String voiceId, String? jobId, Completer<PcmAudio> done})
      >[];
  final cancelled = <String>{};

  void finish([int? index, List<String> unknownWords = const []]) =>
      requests[index ?? requests.length - 1].done.complete(
        PcmAudio(fakeAudio('x' * 9).samples, unknownWords: unknownWords),
      );
  void fail(TtsException error) => requests.last.done.completeError(error);

  @override
  Future<PcmAudio> synthesize(
    String text, {
    required String voiceId,
    double speed = 1,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) {
    expect(priority, TtsPriority.preview);
    expect(cancelled, isNot(contains(jobId)), reason: 'mã đã huỷ bị dùng lại');
    final done = Completer<PcmAudio>();
    requests.add((text: text, voiceId: voiceId, jobId: jobId, done: done));
    return done.future;
  }

  @override
  void cancel(String jobId) => cancelled.add(jobId);

  @override
  Future<void> releaseRemoved() async {}

  @override
  void enterBackground() {}

  @override
  void enterForeground() {}

  @override
  Future<void> close() async {}
}

/// Mỗi câu phát đến khi test gọi [finish], hoặc bị dừng.
class FakePcmPlayer implements PcmPlayer {
  int played = 0;
  bool broken = false;
  bool disposed = false;
  Completer<void>? _playing;

  void finish() {
    _playing?.complete();
    _playing = null;
  }

  @override
  bool get isPlaying => _playing != null;

  @override
  Duration get position => Duration.zero;

  @override
  Future<void> play(PcmAudio audio) {
    if (disposed) throw const PcmPlayerClosedException();
    if (broken) throw Exception('hỏng');
    finish();
    played++;
    return (_playing = Completer()).future;
  }

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> dispose() async {
    disposed = true;
    finish();
  }
}
