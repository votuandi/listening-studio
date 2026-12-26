import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_download_service.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/models/model_transfer.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/assigned_voices.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/audio_cache_repository.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/model_fixtures.dart';
import '../../support/patience.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

/// Gói giải nén ra 2,5 MB, hiện là 3 MB; tệp tải về chỉ vài KB.
final _archive = packModel({'model.onnx': List.filled(2500000, 7)});

ModelPackage _package(VoicePack pack, [String version = '1']) =>
    ModelPackage.fromJson(
      manifestEntry(
        _archive,
        pack: pack,
        version: version,
        voices: pack.voiceCount,
      ),
    );

/// App chạy với kho model, cache audio và DB thật trên đĩa tạm; chỉ phần tải
/// qua mạng là giả.
class _World {
  _World(this.tester);

  final WidgetTester tester;
  final root = Directory.systemTemp.createTempSync('ls_manage_');
  final db = openTestDatabase();
  final transfer = FakeModelTransfer();
  final network = FakeNetworkMonitor(NetworkType.wifi);
  final events = ReceivePort();
  final log = <Object?>[];
  void Function(Object? event)? onEvent;
  var manifest = [_package(VoicePack.standard), _package(VoicePack.light)];

  late final store = ModelStore(
    Directory('${root.path}/models'),
    FakeDeviceStorage(),
  );
  late final cache = AudioCacheStore(
    Directory('${root.path}/audio_cache'),
    AudioCacheRepository(db),
  );
  late final service = ModelDownloadService(
    store: store,
    transfer: transfer,
    network: network,
    loadManifest: () async => ModelManifest(manifest),
  );

  Future<T> real<T>(Future<T> Function() body) => runDb(tester, body);

  /// Chờ việc thật (đĩa, isolate) xen với vẽ khung hình.
  Future<void> until(bool Function() test, String what) async {
    for (final patience = Patience(); !patience.isOver;) {
      if (test()) return;
      await real(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    fail('Không thấy: $what');
  }

  Future<void> see(String text) =>
      until(() => find.textContaining(text).evaluate().isNotEmpty, text);
  Future<void> gone(String text) =>
      until(() => find.textContaining(text).evaluate().isEmpty, 'mất $text');

  Future<void> putArchive(ModelPackage package) async {
    final file = store.archive(package);
    await file.create(recursive: true);
    await file.writeAsBytes(_archive);
  }

  Future<void> open(List<VoicePack> packs, {int cacheBytes = 0}) async {
    addTearDown(() => root.deleteSync(recursive: true));
    addTearDown(events.close);
    events.listen((event) {
      log.add(event);
      onEvent?.call(event);
    });
    await real(() async {
      await store.prepare();
      for (final pack in packs) {
        await putArchive(_package(pack));
        await store.install(_package(pack));
      }
      if (packs.isNotEmpty) store.writeDefault(packs.first);
      if (cacheBytes > 0) {
        final file = File('${cache.directory.path}/a.wav');
        await file.create(recursive: true);
        await file.writeAsBytes(List.filled(cacheBytes, 1));
      }
      await service.open();
    });
    setScreen(tester, const Size(390, 1100));
    await pumpApp(
      tester,
      downloads: service,
      loadManifest: () async => ModelManifest(manifest),
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        networkMonitorProvider.overrideWithValue(network),
        audioCacheStoreProvider.overrideWith((ref) => cache),
        ttsBackendsProvider.overrideWithValue((voiceId) async {
          final package = (await store.installed())
              .where((p) => p.id == findTtsVoice(voiceId)!.pack.modelId)
              .firstOrNull;
          if (package == null) throw const TtsVoiceUnavailableException();
          return FakeTtsBackendSpec(
            events.sendPort,
            key: store.directory(package).path,
            sentenceTime: const Duration(seconds: 2),
          );
        }),
      ],
    );
    await tap(find.text('Cài đặt'));
    await tap(find.text('Gói giọng đọc'));
    await see('Dung lượng app đang dùng');
    await see('Cache audio ');
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Nút trong hộp thoại đang mở.
  Future<void> confirm(String label) => tap(
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
  );

  Finder card(VoicePack pack) => find.ancestor(
    of: find.text(pack == VoicePack.standard ? 'Chuẩn' : 'Nhẹ'),
    matching: find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_PackCard',
    ),
  );
  Finder inCard(VoicePack pack, String text) =>
      find.descendant(of: card(pack), matching: find.textContaining(text));

  bool onDisk(VoicePack pack) =>
      Directory('${store.root.path}/installed/${pack.modelId}').existsSync();

  Future<int> addProject(List<String> voiceIds) => real(() async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    final project = await container
        .read(projectRepositoryProvider)
        .create(
          title: 'Hotel',
          type: ProjectType.dialogue,
          accent: ProjectAccent.uk,
        );
    for (final voiceId in voiceIds) {
      await container
          .read(characterRepositoryProvider)
          .create(projectId: project.id, name: voiceId, voiceId: voiceId);
    }
    return project.id;
  });

  /// `voice_id` trong DB, theo thứ tự nhân vật.
  Future<List<String?>> assigned(int projectId) => real(
    () async => [
      for (final character in await CharacterRepository(
        db,
      ).getByProject(projectId))
        character.voiceId,
    ],
  );

  /// Giọng đang đọc cho từng nhân vật.
  Future<List<TtsVoice>> voicesOf(int projectId) => real(() async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    final voices = container.listen(
      spokenVoicesProvider(projectId).future,
      (_, _) {},
    );
    try {
      return [...(await voices.read()).values];
    } finally {
      voices.close();
    }
  });
}

void main() {
  testWidgets(
    'hành trình: gói Chuẩn mặc định, tải gói Nhẹ rồi đặt làm mặc định',
    (tester) async {
      final world = _World(tester);
      await world.open([VoicePack.standard], cacheBytes: 1500000);
      // Model 3 MB và cache 2 MB tách riêng.
      expect(find.text('Giọng đọc 3 MB'), findsOneWidget);
      expect(find.text('Cache audio 2 MB'), findsOneWidget);
      expect(find.text('5 MB'), findsOneWidget);
      expect(
        world.inCard(VoicePack.standard, 'Bản 1 · 10 giọng · 3 MB'),
        findsOneWidget,
      );
      expect(world.inCard(VoicePack.standard, 'Mặc định'), findsOneWidget);
      expect(world.inCard(VoicePack.light, 'Chưa tải'), findsOneWidget);

      await world.tap(find.text('Tải'));
      await world.until(() => world.transfer.started.isNotEmpty, 'bắt đầu tải');
      world.transfer
        ..state(TransferState.running)
        ..progress(0.4);
      await world.see('Đang tải giọng đọc 40%');
      expect(find.text('Tải'), findsNothing);

      await world.real(() => world.putArchive(_package(VoicePack.light)));
      world.transfer.state(TransferState.done);
      await world.see('Đặt làm mặc định');
      await world.see('Giọng đọc 6 MB');
      expect(world.inCard(VoicePack.standard, 'Mặc định'), findsOneWidget);

      final project = await world.addProject(['bf_emma', 'bf_isabella']);
      await world.tap(find.text('Đặt làm mặc định'));
      expect(
        find.textContaining('gói Chuẩn sẽ được đọc bằng giọng tương đương'),
        findsOneWidget,
      );
      await world.confirm('Huỷ');
      expect(world.service.defaultPack, VoicePack.standard);
      expect((await world.voicesOf(project)).first.id, 'bf_emma');

      await world.tap(find.text('Đặt làm mặc định'));
      await world.confirm('Đổi gói');
      await world.until(
        () => world.inCard(VoicePack.light, 'Mặc định').evaluate().isNotEmpty,
        'gói Nhẹ là mặc định',
      );
      final voices = await world.voicesOf(project);
      expect(voices.map((voice) => voice.pack).toSet(), {VoicePack.light});
      expect(voices.map((voice) => voice.gender).toSet(), {VoiceGender.female});
      expect(voices.toSet(), hasLength(2));

      await world.tap(find.byType(BackButton));
      await tester.tap(find.text('Giọng đọc'));
      await settle(tester);
      expect(find.textContaining('Gói Nhẹ · 8 giọng'), findsOneWidget);
    },
  );

  testWidgets('xoá cache: hỏi trước, xoá xong về 0 MB, gói giọng còn nguyên', (
    tester,
  ) async {
    final world = _World(tester);
    await world.open([VoicePack.standard], cacheBytes: 1500000);
    await world.tap(find.text('Xoá cache audio (2 MB)'));
    await world.confirm('Huỷ');
    expect(world.cache.directory.existsSync(), isTrue);

    await world.tap(find.text('Xoá cache audio (2 MB)'));
    await world.confirm('Xoá');
    await world.see('Xoá cache audio (0 MB)');
    expect(find.text('Cache audio 0 MB'), findsOneWidget);
    expect(find.text('Giọng đọc 3 MB'), findsOneWidget);
    expect(world.cache.directory.existsSync(), isFalse);
    expect(world.onDisk(VoicePack.standard), isTrue);
    expect(
      tester
          .widget<AppButton>(
            find.widgetWithText(AppButton, 'Xoá cache audio (0 MB)'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('xoá gói mặc định: hỏi, chuyển sang gói còn lại và đổi giọng', (
    tester,
  ) async {
    final world = _World(tester);
    await world.open([VoicePack.standard, VoicePack.light]);
    final project = await world.addProject(['bm_george', 'af_heart']);

    await world.tap(world.inCard(VoicePack.standard, 'Xoá gói'));
    expect(
      find.textContaining('gói mặc định. App sẽ chuyển sang gói Nhẹ'),
      findsOneWidget,
    );
    await world.confirm('Huỷ');
    expect(world.onDisk(VoicePack.standard), isTrue);

    await world.tap(world.inCard(VoicePack.standard, 'Xoá gói'));
    await world.confirm('Xoá gói');
    await world.until(() => !world.onDisk(VoicePack.standard), 'mất tệp');
    await world.see('Giọng đọc 3 MB');
    expect(world.inCard(VoicePack.light, 'Mặc định'), findsOneWidget);
    expect(world.inCard(VoicePack.standard, 'Chưa tải'), findsOneWidget);
    final voices = await world.voicesOf(project);
    expect(voices.map((voice) => (voice.pack, voice.gender)), [
      (VoicePack.light, VoiceGender.male),
      (VoicePack.light, VoiceGender.female),
    ]);
  });

  testWidgets('xoá gói không mặc định: lời hỏi không nói đổi gói', (
    tester,
  ) async {
    final world = _World(tester);
    await world.open([VoicePack.standard, VoicePack.light]);
    await world.tap(world.inCard(VoicePack.light, 'Xoá gói'));
    expect(
      find.text('Muốn dùng lại gói này thì phải tải lại.'),
      findsOneWidget,
    );
    await world.confirm('Xoá gói');
    await world.until(() => !world.onDisk(VoicePack.light), 'mất tệp');
    expect(world.service.defaultPack, VoicePack.standard);
  });

  testWidgets(
    'xoá gói cuối: giọng trong bài giữ nguyên, cài gói khác thì đổi',
    (tester) async {
      final world = _World(tester);
      await world.open([VoicePack.standard]);
      final project = await world.addProject(['bm_george']);
      await world.tap(find.text('Xoá gói'));
      expect(find.textContaining('gói duy nhất trên máy'), findsOneWidget);
      expect(
        find.textContaining('được đọc bằng giọng tương đương'),
        findsOneWidget,
      );
      await world.confirm('Xoá gói');
      await world.until(() => !world.onDisk(VoicePack.standard), 'mất tệp');
      await world.see('Giọng đọc 0 MB');
      expect(find.text('Mặc định'), findsNothing);
      expect(await world.assigned(project), ['bm_george']);
      expect(await world.voicesOf(project), isEmpty);

      await world.until(
        () => tester
            .widgetList<AppButton>(find.widgetWithText(AppButton, 'Tải'))
            .every((button) => button.onPressed != null),
        'bấm được Tải',
      );
      await world.tap(find.text('Tải').last);
      await world.until(() => world.transfer.started.isNotEmpty, 'bắt đầu tải');
      await world.real(() => world.putArchive(_package(VoicePack.light)));
      world.transfer.state(TransferState.done);
      await world.until(
        () => world.inCard(VoicePack.light, 'Mặc định').evaluate().isNotEmpty,
        'gói Nhẹ là mặc định',
      );
      expect((await world.voicesOf(project)).single.pack, VoicePack.light);
      expect(await world.assigned(project), ['bm_george']);
    },
  );

  testWidgets('xoá gói khi engine đang đọc: câu đọc đủ, model trả xong rồi mới '
      'mất tệp', (tester) async {
    final world = _World(tester);
    await world.open([VoicePack.standard]);
    final engine = ProviderScope.containerOf(tester.element(find.byType(App)))
        .read(ttsEngineProvider);
    final model =
        '${world.store.directory(_package(VoicePack.standard)).path}'
        '/model.onnx';
    // Lúc model được trả thì tệp phải còn.
    bool? presentAtDispose;
    world.onEvent = (event) {
      if ('$event'.startsWith('dispose')) {
        presentAtDispose = File(model).existsSync();
      }
    };
    await world.tap(find.text('Xoá gói'));
    PcmAudio? audio;
    Object? error;
    await world.real(() async {
      engine
          .synthesize('One.', voiceId: 'bf_emma')
          .then((value) => audio = value)
          .ignore();
      engine
          .synthesize('Two.', voiceId: 'bf_emma')
          .then<void>((_) {}, onError: (Object e) => error = e)
          .ignore();
    });
    await world.until(() => world.log.contains('start One.'), 'đang đọc');
    await world.confirm('Xoá gói');
    await world.until(() => !world.onDisk(VoicePack.standard), 'mất tệp');
    await world.until(() => presentAtDispose != null, 'trả model');
    expect(world.log, contains('end One.'));
    expect(world.log, isNot(contains('start Two.')));
    expect(audio!.samples, fakeAudio('One.').samples);
    expect(error, isA<TtsVoiceUnavailableException>());
  });

  testWidgets('đổi mặc định rồi đổi lại: giọng đã gán không bị ghi đè', (
    tester,
  ) async {
    final world = _World(tester);
    await world.open([VoicePack.standard, VoicePack.light]);
    final project = await world.addProject(['bm_george', 'bm_fable']);
    for (final pack in [VoicePack.light, VoicePack.standard]) {
      await world.tap(find.text('Đặt làm mặc định'));
      await world.confirm('Đổi gói');
      await world.until(
        () => world.inCard(pack, 'Mặc định').evaluate().isNotEmpty,
        '${pack.name} là mặc định',
      );
      expect(await world.assigned(project), ['bm_george', 'bm_fable']);
      final voices = await world.voicesOf(project);
      expect(voices.map((voice) => voice.pack), [pack, pack]);
      expect(voices.toSet(), hasLength(2));
      if (pack == VoicePack.standard) {
        expect(voices.map((voice) => voice.id), ['bm_george', 'bm_fable']);
      }
    }
  });

  testWidgets('xoá gói khi gói kia đang tải: dung lượng được đo lại', (
    tester,
  ) async {
    final world = _World(tester);
    await world.open([VoicePack.standard]);
    await world.tap(find.text('Tải'));
    await world.until(() => world.transfer.started.isNotEmpty, 'bắt đầu tải');
    world.transfer
      ..state(TransferState.running)
      ..progress(0.4);
    await world.see('Đang tải giọng đọc 40%');
    await world.tap(find.text('Xoá gói'));
    await world.confirm('Xoá gói');
    await world.see('Giọng đọc 0 MB');
    expect(find.textContaining('Đang tải giọng đọc 40%'), findsOneWidget);
  });

  testWidgets('có bản mới thì hiện Cập nhật, cài xong thì hết', (tester) async {
    final world = _World(tester)
      ..manifest = [
        _package(VoicePack.standard, '1.1'),
        _package(VoicePack.light),
      ];
    await world.open([VoicePack.standard, VoicePack.light]);
    expect(find.text('Cập nhật'), findsOneWidget);
    expect(world.inCard(VoicePack.standard, 'Có bản mới 1.1'), findsOneWidget);

    await world.tap(find.text('Cập nhật'));
    await world.until(() => world.transfer.started.isNotEmpty, 'bắt đầu tải');
    expect(find.text('Cập nhật'), findsNothing);
    final next = _package(VoicePack.standard, '1.1');
    await world.real(() => world.putArchive(next));
    world.transfer.state(TransferState.done);
    await world.see('Bản 1.1');
    expect(find.text('Cập nhật'), findsNothing);
    expect(
      world.store.directory(_package(VoicePack.standard)).existsSync(),
      isFalse,
    );
    expect(world.inCard(VoicePack.standard, 'Mặc định'), findsOneWidget);
  });

  testWidgets('manifest cũ hơn: không hiện Cập nhật', (tester) async {
    final world = _World(tester)
      ..manifest = [_package(VoicePack.standard, '0.9')];
    await world.open([VoicePack.standard]);
    expect(find.text('Cập nhật'), findsNothing);
  });

  testWidgets('đang dùng 4G: hỏi trước khi tải, đóng hộp thoại thì thôi', (
    tester,
  ) async {
    final downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.standard,
    });
    await _pump(tester, downloads, network: NetworkType.mobile);
    await tester.tap(find.text('Tải'));
    await tester.pumpAndSettle();
    expect(find.textContaining('qua 4G?'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(downloads.requests, isEmpty);

    await tester.tap(find.text('Tải'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tải ngay'));
    await tester.pumpAndSettle();
    expect(downloads.requests, [(pack: VoicePack.light, allowMobile: true)]);
  });

  testWidgets('đang tải bản mới của một gói thì không bấm tải gói kia được', (
    tester,
  ) async {
    final downloads = FakeVoicePackDownloads(
      const VoicePackDownloading(VoicePack.standard, 0.4),
      {VoicePack.standard},
    );
    await _pump(tester, downloads);
    expect(
      tester.widget<AppButton>(find.widgetWithText(AppButton, 'Tải')).onPressed,
      isNull,
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn 320 dp, chữ gấp đôi, nền ${brightness.name}: không tràn', (
      tester,
    ) async {
      // Đủ cao để chữ không bị cắt ở mép cuộn khi đo tương phản.
      setScreen(tester, const Size(320, 2400), textScale: 2);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      for (final status in const [
        VoicePackReady(),
        VoicePackDownloading(VoicePack.light, 0.4, totalBytes: 25000000),
      ]) {
        final downloads = FakeVoicePackDownloads(status, {...VoicePack.values})
          ..bytes = {VoicePack.standard: 128000000, VoicePack.light: 31000000};
        await _pump(
          tester,
          downloads,
          manifest: [_package(VoicePack.standard, '1.1')],
        );
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        // Màn thấp thật: nút dưới đáy và danh sách chia nhau chỗ còn lại.
        tester.view.physicalSize = const Size(320, 480);
        await settle(tester);
        await tester.drag(find.byType(ListView), const Offset(0, -2000));
        await settle(tester);
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(320, 2400);
      }
    });
  }
}

/// Mở màn với trình tải giả, cho phần chỉ xét giao diện.
Future<void> _pump(
  WidgetTester tester,
  FakeVoicePackDownloads downloads, {
  NetworkType network = NetworkType.wifi,
  List<ModelPackage> manifest = const [],
}) async {
  final directory = Directory.systemTemp.createTempSync('ls_manage_');
  addTearDown(() => directory.deleteSync(recursive: true));
  await pumpApp(
    tester,
    downloads: downloads,
    loadManifest: () async => ModelManifest(manifest),
    overrides: [
      networkMonitorProvider.overrideWithValue(FakeNetworkMonitor(network)),
      audioCacheStoreProvider.overrideWith(
        (ref) =>
            AudioCacheStore(directory, ref.watch(audioCacheRepositoryProvider)),
      ),
    ],
  );
  await tester.tap(find.text('Cài đặt'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Gói giọng đọc'));
  await settle(tester);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await settle(tester);
}
