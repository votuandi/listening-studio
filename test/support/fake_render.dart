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
  final cancelled = <String>{};
  final hold = <String>{};

  /// Lỗi trả về cho một câu, dùng lần lượt; hết thì đọc bình thường.
  final errors = <String, List<TtsException>>{};
  final unknownWords = <String, List<String>>{};
  final _held = <String, Completer<void>>{};
  TtsPriority? lastPriority;

  bool isReading(String text) => _held.containsKey(text);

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
    if (hold.contains(text)) await (_held[text] = Completer()).future;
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

/// Trình phát bài nghe giả.
class FakeLessonPlayer implements LessonPlayer {
  final calls = <String>[];
  final _playing = StreamController<bool>.broadcast();
  bool broken = false;

  void end() => _playing.add(false);

  @override
  Future<void> play(String path) async {
    if (broken) throw Exception('hỏng');
    calls.add('play $path');
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing.add(false);
  }

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Stream<Duration> get position => const Stream.empty();

  @override
  Future<void> dispose() async => calls.add('dispose');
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

/// Đợi tới khi [condition] đúng.
Future<void> until(bool Function() condition, [String what = '']) async {
  for (var i = 0; i < 400; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('chờ quá lâu $what');
}
