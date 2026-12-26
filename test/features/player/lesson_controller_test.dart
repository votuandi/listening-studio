import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/player/lesson_controller.dart';

import '../../support/fake_render.dart';
import '../../support/fakes.dart';
import '../../support/test_database.dart';

const _rate = 24000;

/// Các câu dài [seconds] giây, mỗi câu một lượt, cách nhau nửa giây.
Timeline _timeline([List<int> seconds = const [10, 10, 10]]) {
  final builder = TimelineBuilder(
    sampleRate: _rate,
    pauses: const Pauses(turn: Duration(milliseconds: 500)),
  );
  for (final (i, length) in seconds.indexed) {
    builder.add(
      segmentId: i + 1,
      text: 'Sentence $i.',
      sampleCount: length * _rate,
    );
  }
  return builder.build();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ProjectAudioRepository audios;
  late ProjectAudioStore store;
  late FakeLessonPlayer player;
  late ProviderContainer container;

  ProviderContainer launch() {
    player = FakeLessonPlayer();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        projectAudioStoreProvider.overrideWith((ref) => store),
        lessonPlayerProvider.overrideWithValue(player),
        voicePackDownloadsProvider.overrideWithValue(FakeVoicePackDownloads()),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    final root = Directory.systemTemp.createTempSync('ls_player_');
    addTearDown(() => root.deleteSync(recursive: true));
    db = openTestDatabase();
    addTearDown(db.close);
    audios = ProjectAudioRepository(db);
    store = ProjectAudioStore(root);
    container = launch();
  });

  /// Ghi một bản bài nghe thật cho bài [projectId].
  Future<String> render(int projectId, [Timeline? timeline]) async {
    timeline ??= _timeline();
    final draft = await store.create(projectId);
    await draft.append(0, Float32List(timeline.sampleCount));
    final directory = await draft.finish(timeline);
    final script = await audios.readScript(projectId, VoicePack.standard);
    await audios.save(
      script!,
      directory: directory,
      duration: timeline.duration,
    );
    return directory;
  }

  Future<int> newProject([String title = 'Farm']) async =>
      (await SegmentRepository(
        db,
      ).createPassage(title: title, accent: ProjectAccent.uk, text: 'One.')).id;

  Future<LessonController> open(int id) async {
    final provider = lessonControllerProvider(id);
    container.listen(provider, (_, _) {});
    final controller = container.read(provider.notifier);
    await controller.start();
    return controller;
  }

  LessonState state(int id) => container.read(lessonControllerProvider(id));

  /// Vị trí trong DB, chờ tới khi đúng [milliseconds].
  Future<void> expectSaved(int id, int milliseconds) => expectLater(
    audios.watch(id).map((row) => row?.positionMs),
    emitsThrough(milliseconds),
  );

  test('mở là phát từ đầu; highlight theo timeline; dừng thì nhớ chỗ, mở lại '
      'app nghe tiếp từ đó', () async {
    final id = await newProject();
    await render(id);
    await open(id);
    expect(player.calls, [startsWith('load '), 'play']);
    expect(player.calls.first, endsWith(' 0 1.0x'));
    expect(player.playback.track!.title, 'Farm');
    expect(state(id).isPlaying, isTrue);
    expect(state(id).sentence, 0);
    player.moveTo(const Duration(milliseconds: 10499));
    expect(state(id).sentence, 0);
    player.moveTo(const Duration(milliseconds: 10500));
    expect(state(id).sentence, 1);
    // Đang phát thì vài giây lưu một lần, phòng khi hệ điều hành tắt app.
    await expectSaved(id, 10499);
    player.moveTo(const Duration(milliseconds: 12000));
    await player.pause();
    expect(state(id).isPlaying, isFalse);
    await expectSaved(id, 12000);

    container.dispose();
    container = launch();
    final controller = await open(id);
    expect(player.calls.first, endsWith(' 12000 1.0x'));
    expect(controller.position.value, const Duration(seconds: 12));
    expect(state(id).sentence, 1);
  });

  test('rời màn thì dừng và nhớ chỗ', () async {
    final id = await newProject();
    await render(id);
    final controller = await open(id);
    player.moveTo(const Duration(seconds: 3));
    controller.leave();
    expect(player.playback.track, isNull);
    await expectSaved(id, 3000);
    // Mở lại khi màn cũ chưa đóng xong.
    await controller.start();
    expect(player.playback.position, const Duration(seconds: 3));
    expect(player.playback.isPlaying, isTrue);
  });

  test('rời màn khi tệp còn đang mở thì không phát nữa', () async {
    final id = await newProject();
    await render(id);
    player.loading = Completer();
    final provider = lessonControllerProvider(id);
    container.listen(provider, (_, _) {});
    final controller = container.read(provider.notifier);
    final starting = controller.start();
    await container.read(lessonProvider(id).future);
    controller.leave();
    player.loading!.complete();
    await starting;
    expect(player.calls, isNot(contains('play')));
  });

  test('nghe hết bài thì lần sau từ đầu', () async {
    final id = await newProject();
    final directory = await render(id);
    await audios.savePosition(
      id,
      directory: directory,
      position: const Duration(seconds: 29),
    );
    final controller = await open(id);
    expect(player.calls.first, endsWith(' 29000 1.0x'));
    player.finish();
    expect(state(id).isPlaying, isFalse);
    expect(controller.position.value, const Duration(seconds: 31));
    await expectSaved(id, 0);
    await controller.play();
    expect(controller.position.value, Duration.zero);
    expect(state(id).isPlaying, isTrue);
  });

  test('đang dừng mà nhảy thì vẫn dừng; không ra ngoài bài', () async {
    final id = await newProject();
    await render(id);
    final controller = await open(id);
    await controller.pause();
    player.calls.clear();
    await controller.seek(const Duration(milliseconds: 21000));
    expect(player.calls, ['seek 21000']);
    expect(state(id), (
      isPlaying: false,
      sentence: 2,
      play: 1,
      speed: 1.0,
      hasFailed: false,
    ));
    await expectSaved(id, 21000);
    await controller.skip(const Duration(seconds: 5));
    await controller.skip(const Duration(seconds: 5));
    expect(controller.position.value, const Duration(seconds: 31));
    await controller.seek(const Duration(seconds: 2));
    await controller.skip(-lessonSkip);
    expect(controller.position.value, Duration.zero);
  });

  test('tốc độ nghe giữ nguyên khi phát lại, không lưu vào bài', () async {
    final id = await newProject();
    await render(id);
    final before = await ProjectRepository(db).findById(id);
    final controller = await open(id);
    await controller.setSpeed(0.75);
    expect(player.calls.last, 'speed 0.75');
    expect(state(id).speed, 0.75);
    // Trình phát bị đóng từ thông báo rồi bấm phát lại.
    player.moveTo(const Duration(seconds: 4));
    await player.stop();
    expect(state(id).isPlaying, isFalse);
    await controller.play();
    expect(player.calls, containsAllInOrder([endsWith(' 4000 0.75x'), 'play']));
    expect(await ProjectRepository(db).findById(id), before);
  });

  test('tạo lại khi đang nghe: bỏ bản cũ, bản mới dừng ở đầu bài và chỗ nghe '
      'cũ không lưu vào nó', () async {
    final id = await newProject();
    await render(id);
    final controller = await open(id);
    player.moveTo(const Duration(seconds: 25));
    final changed = Completer<void>();
    container.listen(lessonProvider(id), (_, lesson) {
      if (lesson.value?.timeline.sentences.length == 1) changed.complete();
    });
    final directory = await render(id, _timeline([2]));
    await changed.future;
    expect(player.playback.track, isNull);
    expect(controller.position.value, Duration.zero);
    expect(state(id).isPlaying, isFalse);
    expect((await audios.find(id))!.positionMs, 0);
    await controller.play();
    expect(player.playback.track!.path, store.wavPath(directory));
    expect(player.calls, contains('load ${store.wavPath(directory)} 0 1.0x'));
  });

  test('xoá bài khi đang nghe thì dừng', () async {
    final id = await newProject();
    await render(id);
    final controller = await open(id);
    final gone = Completer<void>();
    container.listen(lessonProvider(id), (_, lesson) {
      if (lesson case AsyncData(value: null)) gone.complete();
    });
    await ProjectRepository(db).delete(id);
    await gone.future;
    expect(player.playback.track, isNull);
    await controller.play();
    expect(state(id).isPlaying, isFalse);
  });

  test('tệp mất hoặc hỏng thì coi như chưa có bài nghe', () async {
    final id = await newProject();
    final directory = await render(id);
    File(store.wavPath(directory)).deleteSync();
    await open(id);
    expect(container.read(lessonProvider(id)).value, isNull);
    expect(player.calls, isEmpty);

    final other = await newProject('Town');
    final broken = await render(other);
    File('${store.root.path}/$broken/timeline.json').writeAsStringSync('{');
    await open(other);
    expect(container.read(lessonProvider(other)).value, isNull);
    expect(player.calls, isEmpty);
  });

  test(
    'không mở được hoặc hỏng giữa chừng: báo lỗi, bấm lại thì nghe tiếp',
    () async {
      final id = await newProject();
      await render(id);
      player.broken = true;
      final controller = await open(id);
      expect(state(id).hasFailed, isTrue);
      expect(state(id).isPlaying, isFalse);
      player.broken = false;
      await controller.play();
      expect(state(id).hasFailed, isFalse);
      expect(state(id).isPlaying, isTrue);
      player
        ..moveTo(const Duration(seconds: 6))
        ..fail();
      expect(state(id).hasFailed, isTrue);
      expect(state(id).isPlaying, isFalse);
      await controller.play();
      expect(player.calls, contains(endsWith(' 6000 1.0x')));
    },
  );

  test(
    'bài khác mở đè: bài đầu dừng và nhớ chỗ, đóng nó không tắt bài sau',
    () async {
      final first = await newProject();
      final second = await newProject('Town');
      await render(first);
      await render(second);
      final controller = await open(first);
      player.moveTo(const Duration(seconds: 3));
      await open(second);
      expect(state(first).isPlaying, isFalse);
      expect(state(second).isPlaying, isTrue);
      await expectSaved(first, 3000);
      controller.leave();
      expect(player.playback.track!.title, 'Town');
      expect(state(second).isPlaying, isTrue);
    },
  );

  test('app đang ở nền thì mở bài không tự kêu; đang nghe thì ra nền vẫn '
      'nghe', () async {
    final binding = TestWidgetsFlutterBinding.instance;
    void go(List<AppLifecycleState> states) =>
        states.forEach(binding.handleAppLifecycleStateChanged);
    const hide = [AppLifecycleState.inactive, AppLifecycleState.hidden];
    const show = [AppLifecycleState.inactive, AppLifecycleState.resumed];
    addTearDown(binding.resetInternalState);
    go([AppLifecycleState.resumed, ...hide]);
    final id = await newProject();
    await render(id);
    final controller = await open(id);
    expect(player.calls, isEmpty);
    go(show);
    await controller.play();
    player.moveTo(const Duration(seconds: 2));
    go(hide);
    expect(state(id).isPlaying, isTrue);
    await expectSaved(id, 2000);
    go(show);
  });

  test('nhảy và đổi tốc độ nghe trong lúc trình phát còn đang nạp: áp dụng khi '
      'nạp xong, không nháy về chỗ cũ', () async {
    final id = await newProject();
    await render(id);
    final loading = player.loading = Completer<void>();
    final provider = lessonControllerProvider(id);
    container.listen(provider, (_, _) {});
    final controller = container.read(provider.notifier);
    final started = controller.start();
    await until(() => player.isLoading);
    await controller.seek(const Duration(seconds: 5));
    await controller.seek(const Duration(seconds: 12));
    await controller.setSpeed(1.25);
    expect(state(id).sentence, 1);
    final sentences = <int?>[];
    container.listen(provider, (_, next) => sentences.add(next.sentence));
    loading.complete();
    await started;
    expect(player.calls, [
      startsWith('load '),
      'speed 1.25',
      'seek 12000',
      'play',
    ]);
    expect(player.playback.position, const Duration(seconds: 12));
    expect(state(id).isPlaying, isTrue);
    expect(sentences.toSet(), {1});
    // Sau đó lại đi theo trình phát.
    player.moveTo(const Duration(seconds: 22));
    expect(state(id).sentence, 2);
  });
}
