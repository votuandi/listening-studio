import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';
import 'package:listening_studio/core/render/lesson_renderer.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/render/render_queue.dart';
import 'package:listening_studio/core/render/render_service.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';

import 'fake_tts_backend.dart';

/// Engine giả cho việc tạo bài: đọc ngay, trừ câu nằm trong [hold] thì chờ test
/// gọi [release]. Mỗi câu dài một mẫu cho mỗi ký tự của bản đọc.
class FakeRenderEngine implements TtsEngine {
  final read = <String>[];

  /// Tốc độ của từng lần đọc, cùng thứ tự với [read].
  final speeds = <double>[];
  final cancelled = <String>{};
  final hold = <String>{};

  /// Lỗi trả về cho một câu, dùng lần lượt; hết thì đọc bình thường.
  final errors = <String, List<TtsException>>{};
  final unknownWords = <String, List<String>>{};
  final _held = <String, Completer<void>>{};
  TtsPriority? lastPriority;

  bool isReading(String text) => _held.containsKey(text);

  final _awaited = <String, Completer<void>>{};

  /// Xong khi engine bắt đầu đọc [text], một câu trong [hold]. Không tự đặt hạn:
  /// câu trước phải ghi xong cache, mà lúc đĩa bận một lần ghi có thể đứng cả
  /// chục giây.
  Future<void> reading(String text) async {
    if (!isReading(text)) await (_awaited[text] ??= Completer()).future;
  }

  void release(String text) {
    hold.remove(text);
    _held.remove(text)!.complete();
  }

  @override
  Future<PcmAudio> synthesize(
    String text, {
    required String voiceId,
    double speed = 1,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) async {
    if (cancelled.contains(jobId)) throw const TtsCancelledException();
    lastPriority = priority;
    read.add(text);
    speeds.add(speed);
    if (hold.contains(text)) {
      final held = _held[text] = Completer();
      _awaited.remove(text)?.complete();
      await held.future;
    }
    if (errors[text] case final list? when list.isNotEmpty) {
      throw list.removeAt(0);
    }
    return PcmAudio(
      fakeAudio(text).samples,
      unknownWords: unknownWords[text] ?? const [],
    );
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

/// Cache trong bộ nhớ, đủ cho cả bài.
class MemoryAudioCache extends Fake implements AudioCacheStore {
  final entries = <String, PcmAudio>{};

  /// Khoá của các câu đang được giữ.
  final held = <String>{};

  @override
  Future<PcmAudio?> read(String hash) async => entries[hash];

  @override
  Future<Set<String>> known(Iterable<String> hashes) async =>
      hashes.where(entries.containsKey).toSet();

  @override
  Future<void> write(
    String hash,
    PcmAudio audio, {
    required String modelId,
  }) async => entries[hash] = audio;

  @override
  Future<void Function()> hold(Iterable<String> hashes) async {
    final keys = {...hashes};
    held.addAll(keys);
    return () => held.removeAll(keys);
  }
}

/// Hàng đợi giả: test tự đặt trạng thái bằng [put].
class FakeRenderQueue extends RenderQueue {
  final calls = <String>[];

  @override
  Map<int, RenderStatus> build() => const {};

  void put(int projectId, RenderStatus? status) => state = {
    ...{...state}..remove(projectId),
    projectId: ?status,
  };

  @override
  void start(int projectId) {
    calls.add('start');
    if (state[projectId] case RenderWaiting() || RenderRunning()) return;
    put(projectId, const RenderWaiting());
  }

  @override
  void cancel(int projectId) {
    calls.add('cancel');
    if (state[projectId] case RenderDone() || RenderFailed() || null) return;
    put(projectId, null);
  }
}

/// Trình phát bài nghe giả: không có đồng hồ, test tự đưa vị trí bằng [moveTo].
class FakeLessonPlayer implements LessonPlayer {
  final calls = <String>[];
  final _changes = StreamController<LessonPlayback>.broadcast(sync: true);
  final _failures = StreamController<void>.broadcast(sync: true);
  LessonPlayback _playback = _stopped;

  /// Không mở được tệp.
  bool broken = false;

  /// Đặt trước [load] thì việc nạp chờ đến khi hoàn tất.
  Completer<void>? loading;
  bool isLoading = false;

  static const LessonPlayback _stopped = (
    track: null,
    isPlaying: false,
    isFinished: false,
    position: Duration.zero,
  );

  void _set({bool? isPlaying, bool isFinished = false, Duration? position}) {
    _playback = (
      track: _playback.track,
      isPlaying: isPlaying ?? _playback.isPlaying,
      isFinished: isFinished,
      position: position ?? _playback.position,
    );
    _changes.add(_playback);
  }

  void moveTo(Duration position) => _set(position: position);

  void finish() => _set(
    isPlaying: false,
    isFinished: true,
    position: _playback.track!.duration,
  );

  /// Tệp mất giữa chừng.
  void fail() {
    _failures.add(null);
    unawaited(stop());
  }

  @override
  LessonPlayback get playback => _playback;

  @override
  Stream<LessonPlayback> get changes => _changes.stream;

  @override
  Stream<void> get failures => _failures.stream;

  @override
  Future<void> load(
    LessonTrack track, {
    Duration position = Duration.zero,
    double speed = 1,
  }) async {
    if (_playback.track != null) _changes.add(_playback);
    _playback = _stopped;
    isLoading = true;
    await loading?.future;
    isLoading = false;
    if (broken) throw Exception('hỏng');
    calls.add('load ${track.path} ${position.inMilliseconds} ${speed}x');
    _playback = (
      track: track,
      isPlaying: false,
      isFinished: false,
      position: position,
    );
    _changes.add(_playback);
  }

  @override
  Future<void> play() async {
    if (_playback.track == null) return;
    calls.add('play');
    _set(
      isPlaying: true,
      position: _playback.isFinished ? Duration.zero : null,
    );
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _set(isPlaying: false);
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek ${position.inMilliseconds}');
    _set(position: position);
  }

  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');

  @override
  Future<void> stop() async {
    calls.add('stop');
    _playback = _stopped;
    _changes.add(_playback);
  }
}

/// Ghi lại mọi lời gọi sang phần native.
class FakeRenderService implements RenderService {
  final calls = <String>[];
  void Function()? expire;

  @override
  set onExpire(void Function()? callback) => expire = callback;

  @override
  Future<void> show(String title, RenderProgress progress) async =>
      calls.add('show $title ${progress.percent}');

  @override
  Future<void> announce(
    int projectId,
    String title, {
    required bool isDone,
  }) async => calls.add('announce $title $isDone');

  @override
  Future<void> stop() async => calls.add('stop');
}

/// Kho tệp trong thư mục tạm, tự xoá khi test xong.
ProjectAudioStore temporaryAudioStore() {
  final root = Directory.systemTemp.createTempSync('ls_render_');
  addTearDown(() => root.deleteSync(recursive: true));
  return ProjectAudioStore(Directory('${root.path}/project_audio'));
}

/// Tên mọi thư mục trong kho.
List<String> storedAudio(ProjectAudioStore store) => [
  if (store.root.existsSync())
    for (final entry in store.root.listSync())
      entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty),
];

/// Đợi tới khi [condition] đúng. Hạn chỉ để báo lỗi trước khi test hết giờ (30
/// giây): việc đang chờ có ghi tệp, lúc đĩa bận có thể đứng cả chục giây. Chờ
/// engine đọc một câu thì dùng [FakeRenderEngine.reading].
Future<void> until(bool Function() condition, [String what = '']) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed.inSeconds >= 25) fail('chờ quá lâu $what');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
