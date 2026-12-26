import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/render/lesson_renderer.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/render/render_queue.dart';
import 'package:listening_studio/core/render/render_service.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import '../../support/fake_render.dart';
import '../../support/fakes.dart';
import '../../support/test_database.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SegmentRepository segments;
  late ProjectAudioStore store;
  late FakeRenderEngine engine;
  late FakeRenderService service;
  late FakeVoicePackDownloads downloads;
  late ProviderContainer container;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    segments = SegmentRepository(db);
    store = temporaryAudioStore();
    engine = FakeRenderEngine();
    service = FakeRenderService();
    downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.standard,
    });
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        ttsEngineProvider.overrideWithValue(engine),
        audioCacheStoreProvider.overrideWith((ref) => MemoryAudioCache()),
        projectAudioStoreProvider.overrideWith((ref) => store),
        renderServiceProvider.overrideWithValue(service),
        voicePackDownloadsProvider.overrideWithValue(downloads),
      ],
    );
    addTearDown(container.dispose);
    container.listen(renderQueueProvider, (_, _) {});
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  Future<int> passage(String title, String text) async =>
      (await segments.createPassage(
        title: title,
        accent: ProjectAccent.uk,
        text: text,
      )).id;
  RenderQueue queue() => container.read(renderQueueProvider.notifier);
  RenderStatus? status(int id) => container.read(renderQueueProvider)[id];
  Future<String?> stored(int id) async {
    final row = await container.read(projectAudioRepositoryProvider).find(id);
    if (row == null) return null;
    final timeline = (await store.readTimeline(row.directory))!;
    return [
      if (row.isStale) 'cũ:',
      for (final sentence in timeline.sentences) sentence.text,
    ].join(' ');
  }

  test(
    'mỗi lúc một bài, bài sau chờ rồi tự chạy; bấm hai lần chỉ tạo một lần',
    () async {
      final a = await passage('A', 'One.');
      final b = await passage('B', 'Two.');
      engine.hold.addAll(['One.', 'Two.']);
      queue()
        ..start(a)
        ..start(a)
        ..start(b)
        ..start(b);
      await until(() => engine.isReading('One.'));
      queue()
        ..start(a)
        ..start(b);
      expect(status(a), isA<RenderRunning>());
      expect(status(b), isA<RenderWaiting>());
      expect(engine.read, ['One.']);
      expect(engine.lastPriority, TtsPriority.render);

      engine.release('One.');
      await until(() => engine.isReading('Two.'));
      expect(status(a), isA<RenderDone>());
      expect(status(b), isA<RenderRunning>());
      expect(service.calls, isNot(contains('stop')));
      engine.release('Two.');
      await until(() => service.calls.contains('stop'));
      expect(status(b), isA<RenderDone>());
      expect([await stored(a), await stored(b)], ['One.', 'Two.']);
      expect(engine.read, ['One.', 'Two.']);
      expect(service.calls.where((call) => call == 'stop'), hasLength(1));
      expect(service.calls.first, 'show A 0');
    },
  );

  test('huỷ bài đang chờ và bài đang tạo; tạo lại được ngay', () async {
    final [a, b, c] = [
      for (final title in ['A', 'B', 'C']) await passage(title, '$title one.'),
    ];
    engine.hold.add('A one.');
    queue()
      ..start(a)
      ..start(b)
      ..start(c);
    await until(() => engine.isReading('A one.'));
    queue().cancel(b);
    expect(status(b), isNull);
    queue()
      ..cancel(a)
      ..start(a);
    expect(status(a), isA<RenderWaiting>());
    await until(() => status(c) is RenderDone);
    engine.release('A one.');
    await until(() => status(a) is RenderDone);
    expect(await stored(b), isNull);
    expect([await stored(a), await stored(c)], ['A one.', 'C one.']);
    // Mỗi lần tạo có mã riêng nên lần sau không dính lệnh huỷ.
    expect(engine.cancelled, hasLength(1));
  });

  test(
    'sửa bài trong lúc tạo: không coi là mới; bấm tạo lại thì lấy chữ mới',
    () async {
      final id = await passage('A', 'One.\n\nTwo.');
      engine.hold.add('Two.');
      queue().start(id);
      await until(() => engine.isReading('Two.'));
      await segments.savePassage(id, 'One.\n\nThree.');
      engine.release('Two.');
      await until(() => status(id) is RenderDone);
      expect(await stored(id), 'cũ: One. Two.');

      engine.hold.add('Three.');
      queue().start(id);
      await until(() => engine.isReading('Three.'));
      await segments.savePassage(id, 'One.\n\nFour.');
      queue().start(id);
      await until(() => status(id) is RenderDone);
      expect(await stored(id), 'One. Four.');
    },
  );

  test('đổi cài đặt trong lúc tạo: không thành đã tạo; bấm tạo lại thì theo '
      'cài đặt mới', () async {
    final projects = ProjectRepository(db);
    final id = await passage('A', 'One.\n\nTwo.');
    Future<AudioStatus> audio() async =>
        (await projects
                .watchAll(activeModelId: VoicePack.standard.modelId)
                .first)
            .single
            .audioStatus;
    for (final (settings, expected, speeds) in const [
      (LessonSettings(speed: 85), AudioStatus.stale, [0.85, 0.85]),
      (
        LessonSettings(speed: 85, turnPauseMs: 0),
        AudioStatus.needsMix,
        <double>[],
      ),
    ]) {
      // Bản đang tạo dùng cài đặt trước đó.
      await segments.savePassage(id, 'One.\n\nTwo.');
      await projects.saveTuning(
        id,
        LessonTuning(LessonSettings(speed: speeds.isEmpty ? 85 : 100)),
      );
      container.invalidate(audioCacheStoreProvider);
      engine.hold.add('Two.');
      queue().start(id);
      await until(() => engine.isReading('Two.'));
      await projects.saveTuning(id, LessonTuning(settings));
      engine.release('Two.');
      await until(() => status(id) is RenderDone);
      expect(await audio(), expected);

      engine.speeds.clear();
      queue().start(id);
      await until(() => status(id) is! RenderDone);
      await until(() => status(id) is RenderDone);
      expect(engine.speeds, speeds);
      expect(await audio(), AudioStatus.ready);
    }
  });

  test('chưa có gói hoặc bài hỏng thì báo lỗi, bài sau vẫn chạy', () async {
    final a = await passage('A', 'One.');
    final b = await passage('B', 'Two.');
    engine.errors['One.'] = [
      const TtsFailedException('hỏng'),
      const TtsFailedException('hỏng'),
    ];
    queue()
      ..start(a)
      ..start(b);
    await until(() => status(b) is RenderDone);
    expect(
      status(a),
      isA<RenderFailed>()
          .having((s) => s.title, 'title', 'A')
          .having((s) => s.error, 'error', isA<RenderSentenceException>()),
    );
    await downloads.remove(VoicePack.standard);
    await until(() => container.read(activeVoicePackProvider) == null);
    queue().start(a);
    await until(() => status(a) is RenderFailed);
    expect((status(a)! as RenderFailed).error, isA<RenderNoVoiceException>());
  });

  test('không còn gói giọng nào: chỉ đổi khoảng nghỉ thì vẫn ghép lại được; '
      'phải đọc lại, hoặc tệp cũ đã mất, thì báo thiếu giọng', () async {
    final projects = ProjectRepository(db);
    final audios = container.read(projectAudioRepositoryProvider);
    final id = await passage('A', 'One. Two.');
    Future<void> create() async {
      queue().start(id);
      await until(
        () => status(id) is RenderWaiting || status(id) is RenderRunning,
      );
      await until(() => status(id) is RenderDone || status(id) is RenderFailed);
    }

    await create();
    await downloads.remove(VoicePack.standard);
    await until(() => container.read(activeVoicePackProvider) == null);
    container.invalidate(audioCacheStoreProvider);
    engine.read.clear();

    await projects.saveTuning(
      id,
      LessonTuning(const LessonSettings(sentencePauseMs: 2000)),
    );
    expect(await audios.findPackForMix(id), VoicePack.standard);
    await create();
    expect(status(id), isA<RenderDone>());
    expect(engine.read, isEmpty);
    final row = (await audios.find(id))!;
    final timeline = (await store.readTimeline(row.directory))!;
    expect(
      timeline.sentences[1].start - timeline.sentences[0].end,
      const Duration(seconds: 2),
    );
    // Không còn gì để ghép.
    expect(await audios.findPackForMix(id), isNull);

    Future<void> expectNoVoice() async {
      await create();
      expect(
        status(id),
        isA<RenderFailed>().having(
          (s) => s.error,
          'error',
          isA<RenderNoVoiceException>(),
        ),
      );
    }

    await projects.saveTuning(
      id,
      LessonTuning(const LessonSettings(speed: 85)),
    );
    expect(await audios.findPackForMix(id), isNull);
    await expectNoVoice();

    await projects.saveTuning(
      id,
      LessonTuning(const LessonSettings(sentencePauseMs: 0)),
    );
    File(store.wavPath(row.directory)).deleteSync();
    await expectNoVoice();
  });

  test('bài đã xoá thì bỏ qua', () async {
    final id = await passage('A', 'One.');
    await ProjectRepository(db).delete(id);
    queue().start(id);
    await until(() => service.calls.contains('stop'));
    expect(status(id), isNull);
    expect(engine.read, isEmpty);
  });

  test(
    'app ở nền: báo khi xong; hết giờ nền thì tạm dừng, mở lại thì tiếp',
    () async {
      final id = await passage('A', 'One. Two.');
      engine.hold.add('One.');
      queue().start(id);
      await until(() => engine.isReading('One.'));
      // Còn đang mở thì không dừng.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      service.expire!();
      engine.release('One.');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(engine.read, ['One.']);

      engine.hold.add('Two.');
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await until(() => engine.isReading('Two.'));
      binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
      engine.release('Two.');
      await until(() => service.calls.contains('stop'));
      expect(service.calls, contains('announce A true'));
    },
  );
}
