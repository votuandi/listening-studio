import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:background_downloader/background_downloader.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_download_service.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/models/model_transfer.dart';
import 'package:listening_studio/core/tts/assigned_voices.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Gói thử 3 MB, dữ liệu ngẫu nhiên nên không nén được.
final _archive = ZipEncoder().encodeBytes(
  Archive()..addFile(
    ArchiveFile.bytes('model.onnx', () {
      final random = Random(7);
      return Uint8List.fromList(
        List.generate(2900000, (_) => random.nextInt(256)),
      );
    }()),
  ),
);

Map<String, Object?> _entry(VoicePack pack, String version) => {
  'id': pack.modelId,
  'version': version,
  'url': '${pack.name}-$version.zip',
  'sha256': '${sha256.convert(_archive)}',
  'size': _archive.length,
  'voices': [
    for (final voice in ttsVoices)
      if (voice.pack == pack) {'id': voice.id},
  ],
};

ModelDownloadService _service(ModelStore store, LoadModelManifest load) =>
    ModelDownloadService(
      store: store,
      transfer: BackgroundModelTransfer(store, (
        notification: 'Listening Studio đang tải giọng đọc',
        cancel: 'Huỷ',
        pause: 'Tạm dừng tải',
        resume: 'Tải tiếp',
      )),
      network: DeviceNetworkMonitor(),
      loadManifest: load,
    );

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => FileDownloader().requireWiFi(RequireWiFi.asSetByTask));

  testWidgets('tải thêm gói, đổi mặc định, cập nhật, xoá gói và xoá cache', (
    tester,
  ) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final manifest = jsonEncode({
      'models': [
        _entry(VoicePack.standard, '1.1'),
        _entry(VoicePack.light, '1'),
      ],
    });
    server.listen((request) {
      final response = request.response;
      if (request.uri.path == '/manifest.json') {
        response.write(manifest);
      } else {
        response
          ..contentLength = _archive.length
          ..add(_archive);
      }
      response.close().ignore();
    });
    Future<ModelManifest> load() => fetchModelManifest(
      Uri.parse('http://127.0.0.1:${server.port}/manifest.json'),
    );

    // Máy đã có gói Chuẩn bản 1.
    final store = await openStore();
    final old = ModelPackage.fromJson({
      ..._entry(VoicePack.standard, '1'),
      'url': 'https://example.com/old.zip',
    });
    await store.archive(old).create(recursive: true);
    await store.archive(old).writeAsBytes(_archive);
    await store.install(old);
    final service = _service(store, load);
    addTearDown(service.close);
    await service.open();
    await openApp(tester, downloads: service, loadManifest: load);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    final cache = await container.read(audioCacheStoreProvider.future);
    await cache.clear();
    addTearDown(cache.clear);
    final cached = File('${cache.directory.path}/a.wav');
    await cached.create(recursive: true);
    await cached.writeAsBytes(Uint8List(1500000));
    final project = await container
        .read(projectRepositoryProvider)
        .create(title: 'Hotel', type: ProjectType.dialogue, accent: Accent.uk);
    final characters = container.read(characterRepositoryProvider);
    await characters.create(
      projectId: project.id,
      name: 'Emma',
      voiceId: 'bf_emma',
    );

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> confirm(String label) => tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
    );

    await tap(find.text('Cài đặt'));
    await tap(find.text('Gói giọng đọc'));
    await waitFor(tester, find.text('Giọng đọc 3 MB'));
    expect(find.text('Cache audio 2 MB'), findsOneWidget);
    expect(find.text('Mặc định'), findsOneWidget);
    expect(find.textContaining('Chưa tải'), findsOneWidget);

    await tap(find.text('Tải'));
    await waitFor(tester, find.text('Đặt làm mặc định'));
    await waitFor(tester, find.text('Giọng đọc 6 MB'));
    expect(service.defaultPack, VoicePack.standard);

    await waitFor(tester, find.text('Có bản mới 1.1'));
    await tap(find.text('Cập nhật'));
    await waitFor(tester, find.textContaining('Bản 1.1'));
    expect(store.directory(old).existsSync(), isFalse);
    expect(find.text('Cập nhật'), findsNothing);

    await tap(find.text('Đặt làm mặc định'));
    expect(find.textContaining('giọng tương đương'), findsOneWidget);
    await confirm('Đổi gói');
    await waitUntil(
      tester,
      () => service.defaultPack == VoicePack.light,
      () => 'chưa đổi gói mặc định',
    );
    final spoken = container.listen(
      spokenVoicesProvider(project.id).future,
      (_, _) {},
    );
    Future<TtsVoice> voice() async => (await spoken.read()).values.single;
    expect((await voice()).pack, VoicePack.light);

    // Gói mặc định giờ là gói Nhẹ, ở thẻ thứ hai.
    await tap(find.text('Xoá gói').last);
    expect(find.textContaining('chuyển sang gói Chuẩn'), findsOneWidget);
    await confirm('Xoá gói');
    final light = Directory('${store.root.path}/installed/kitten-nano-int8');
    await waitUntil(tester, () => !light.existsSync(), () => 'còn tệp gói Nhẹ');
    await waitFor(tester, find.text('Giọng đọc 3 MB'));
    expect(service.defaultPack, VoicePack.standard);
    expect((await voice()).id, 'bf_emma');
    expect(
      (await characters.getByProject(project.id)).single.voiceId,
      'bf_emma',
    );

    await tap(find.text('Xoá cache audio (2 MB)'));
    await confirm('Xoá');
    await waitFor(tester, find.text('Cache audio 0 MB'));
    expect(cached.existsSync(), isFalse);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets(
    'model thật: xoá gói khi đang đọc, không còn giữ tệp, gói kia đọc được',
    (tester) async {
      final store = await openStore();
      await installPack(store, VoicePack.standard);
      await installPack(store, VoicePack.light);
      final service = _service(store, () async => const ModelManifest([]));
      addTearDown(service.close);
      await service.open();
      await openApp(
        tester,
        downloads: service,
        ttsBackends: installedPackBackends(() async => store),
      );
      final engine = ProviderScope.containerOf(tester.element(find.byType(App)))
          .read(ttsEngineProvider);
      await engine.synthesize('Ready.', voiceId: 'bf_emma');

      final reading = engine.synthesize(
        'The train to London leaves from platform nine in ten minutes.',
        voiceId: 'bf_emma',
      );
      final waiting = expectLater(
        engine.synthesize('This one waits.', voiceId: 'bf_emma'),
        throwsA(isA<TtsVoiceUnavailableException>()),
      );
      await service.remove(VoicePack.standard);
      expect((await reading).durationMs, greaterThan(1500));
      await waiting;
      expect(service.defaultPack, VoicePack.light);
      expect(
        Directory('${store.root.path}/installed/kokoro-82m-int8').existsSync(),
        isFalse,
      );
      expect(_openFiles().where((path) => path.contains('kokoro')), isEmpty);

      final audio = await engine.synthesize(
        'The train is leaving now.',
        voiceId: 'expr-voice-2-f',
      );
      expect(audio.durationMs, greaterThan(500));
    },
    skip: !hasModelPacks,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

/// Tệp mà tiến trình app còn mở hoặc còn ánh xạ vào bộ nhớ.
List<String> _openFiles() => [
  ...File('/proc/self/maps').readAsLinesSync(),
  for (final fd in Directory('/proc/self/fd').listSync(followLinks: false))
    if (fd is Link)
      () {
        try {
          return fd.targetSync();
        } on FileSystemException {
          return '';
        }
      }(),
];
