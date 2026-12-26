import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';

const _track = (path: 'a.wav', title: 'Farm', duration: Duration(seconds: 30));

/// `AudioPlayer` giả: nhảy chỉ xong khi test cho xong, vị trí do test đặt.
class _FakeAudioPlayer extends Fake implements AudioPlayer {
  final calls = <String>[];
  final seeks = <Completer<void>>[];
  final events = StreamController<PlayerEvent>.broadcast(sync: true);
  final states = StreamController<ProcessingState>.broadcast(sync: true);
  final errors = StreamController<PlayerException>.broadcast(sync: true);

  @override
  bool playing = false;
  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  Duration position = Duration.zero;
  @override
  double speed = 1;
  @override
  Duration get bufferedPosition => position;

  @override
  Stream<PlayerEvent> get playerEventStream => events.stream;
  @override
  Stream<ProcessingState> get processingStateStream => states.stream;
  @override
  Stream<PlayerException> get errorStream => errors.stream;

  void close() {
    events.close();
    states.close();
    errors.close();
  }

  /// Lượt phát sau vẫn dừng trình phát của test trước, xem `PlaybackTurn`.
  void report() {
    if (!events.isClosed) events.add(PlayerEvent(playing: playing));
  }

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    position = initialPosition ?? Duration.zero;
    processingState = ProcessingState.ready;
    return null;
  }

  @override
  Future<void> play() async {
    playing = true;
    report();
  }

  @override
  Future<void> pause() async {
    playing = false;
    report();
  }

  @override
  Future<void> seek(Duration? position, {int? index}) {
    calls.add('seek ${position!.inMilliseconds}');
    final done = Completer<void>();
    seeks.add(done);
    return done.future;
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed = speed;
    calls.add('speed $speed');
  }

  @override
  Future<void> stop() async {
    playing = false;
    processingState = ProcessingState.idle;
  }
}

void main() {
  late _FakeAudioPlayer audio;
  late BackgroundLessonPlayer player;
  late List<LessonPlayback> changes;

  /// Đã nạp bài dài 30 giây và đang phát.
  void playing(void Function(FakeAsync async) body) => fakeAsync((async) {
    audio = _FakeAudioPlayer();
    player = BackgroundLessonPlayer.test(audio);
    changes = [];
    player.changes.listen(changes.add);
    unawaited(player.load(_track));
    async.flushMicrotasks();
    unawaited(player.play());
    async.flushMicrotasks();
    audio.calls.clear();
    changes.clear();
    body(async);
    unawaited(player.stop());
    async.flushMicrotasks();
    // Đóng rồi thì không còn đồng hồ nào chạy.
    expect(async.pendingTimers, isEmpty);
    audio.close();
  });

  Duration at(int milliseconds) => Duration(milliseconds: milliseconds);

  test('đang phát thì báo vị trí mỗi 50 ms, dừng thì thôi', () {
    playing((async) {
      for (var i = 1; i <= 4; i++) {
        audio.position = at(i * 50);
        async.elapse(at(50));
      }
      expect(
        [for (final change in changes) change.position],
        [at(50), at(100), at(150), at(200)],
      );
      unawaited(player.pause());
      async.flushMicrotasks();
      changes.clear();
      async.elapse(const Duration(seconds: 1));
      expect(changes, isEmpty);
    });
  });

  test('đang nhảy thì báo chỗ sẽ tới, không báo vị trí cũ; nhảy liền hai lần '
      'thì theo lần sau', () {
    playing((async) {
      audio.position = at(1000);
      unawaited(player.seek(at(10000)));
      async.elapse(at(50));
      unawaited(player.seek(at(20000)));
      async.elapse(at(50));
      // Lần đầu xong trước: trình phát đang ở chỗ của lần đầu.
      audio.position = at(10000);
      audio.seeks[0].complete();
      async.elapse(at(50));
      expect(
        [for (final change in changes) change.position],
        [at(10000), at(20000), at(20000)],
      );
      changes.clear();
      audio.position = at(20000);
      audio.seeks[1].complete();
      async.flushMicrotasks();
      audio.position = at(20050);
      async.elapse(at(50));
      expect(
        [for (final change in changes) change.position],
        [at(20000), at(20050)],
      );
    });
  });

  test('nhảy ra ngoài bài thì lấy đầu hoặc cuối bài', () {
    playing((async) {
      unawaited(player.seek(at(-5000)));
      unawaited(player.seek(at(99000)));
      expect(audio.calls, ['seek 0', 'seek 30000']);
      for (final seek in audio.seeks) {
        seek.complete();
      }
      async.flushMicrotasks();
    });
  });

  test('đổi tốc độ lúc đang phát thì nhảy lại đúng chỗ đang nghe; lúc dừng thì '
      'không nhảy', () {
    playing((async) {
      audio.position = at(7000);
      unawaited(player.setSpeed(1.5));
      async.flushMicrotasks();
      expect(audio.calls, ['speed 1.5', 'seek 7000']);
      // Trình phát tính nhầm vị trí theo tốc độ mới trong lúc chờ.
      audio.position = at(7250);
      async.elapse(at(50));
      expect(changes.last.position, at(7000));
      audio.position = at(7000);
      audio.seeks.single.complete();
      async.flushMicrotasks();

      unawaited(player.pause());
      async.flushMicrotasks();
      audio.calls.clear();
      unawaited(player.setSpeed(1));
      async.flushMicrotasks();
      expect(audio.calls, ['speed 1.0']);
    });
  });
}
