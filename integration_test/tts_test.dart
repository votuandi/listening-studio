import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'common/app.dart';

/// Gói do `tool/pack_models.dart` tạo, đẩy vào máy bằng `adb push` theo
/// `docs/model-manifest.md`. Model quá nặng để commit nên thiếu gói thì các
/// test đọc bằng model thật bị bỏ qua (skip), không tính là đạt.
final _packs = Directory('/data/local/tmp/ls_model_packs');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final manifest = File('${_packs.path}/manifest.json');
  final hasPacks = manifest.existsSync();

  Future<ModelStore> openStore() async {
    final support = await getApplicationSupportDirectory();
    final root = Directory('${support.path}/models_tts_test');
    if (root.existsSync()) root.deleteSync(recursive: true);
    addTearDown(() => root.deleteSync(recursive: true));
    final store = ModelStore(root, const NativeDeviceStorage());
    await store.prepare();
    return store;
  }

  Future<void> install(ModelStore store, VoicePack pack) async {
    final packages = ModelManifest.parse(
      manifest.readAsStringSync(),
      url: Uri.parse('https://example.com/manifest.json'),
    );
    final package = packages.find(pack.modelId)!;
    final archive = store.archive(package);
    await archive.create(recursive: true);
    await File('${_packs.path}/${package.url.pathSegments.last}')
        .copy(archive.path);
    await store.install(package);
  }

  /// Đợi [finder] bằng khung hình thật.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final end = DateTime.now().add(const Duration(minutes: 2));
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) fail('Không thấy $finder');
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('chưa cài gói: trang /dev/tts báo lỗi, không sập', (
    tester,
  ) async {
    final store = await openStore();
    await openApp(
      tester,
      ttsBackends: installedPackBackends(() async => store),
    );
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thử giọng đọc'));
    await tester.tap(find.text('Thử giọng đọc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đọc'));
    await waitFor(tester, find.text('Chưa cài gói có giọng này'));
  });

  for (final (pack, voice) in [
    (VoicePack.light, 'expr-voice-2-f'),
    (VoicePack.standard, 'bf_emma'),
  ]) {
    testWidgets(
      'model thật ${pack.name}: đọc, huỷ, lỗi đầu vào',
      (tester) async {
        final store = await openStore();
        await install(store, pack);
        final engine = TtsEngine(installedPackBackends(() async => store));
        addTearDown(engine.close);

        // Khoảng dài nhất mà isolate chính không chạy được, lúc nạp và lúc đọc.
        final watch = Stopwatch()..start();
        var last = 0;
        var longestGap = 0;
        final ticker = Timer.periodic(const Duration(milliseconds: 10), (_) {
          final now = watch.elapsedMilliseconds;
          longestGap = max(longestGap, now - last);
          last = now;
        });
        const text = 'Hello, my name is Anna.';
        final audio = await engine.synthesize(text, voiceId: voice);
        final firstMs = watch.elapsedMilliseconds;
        final fast = await engine.synthesize(text, voiceId: voice, speed: 1.5);
        ticker.cancel();
        // Chỉ để xem, máy ảo không nói lên tốc độ máy thật.
        debugPrint(
          jsonEncode({
            'pack': pack.name,
            'first_ms': firstMs,
            'audio_ms': audio.durationMs,
            'longest_main_gap_ms': longestGap,
          }),
        );
        expect(audio.durationMs, inInclusiveRange(1000, 5000));
        expect(fast.durationMs, lessThan(audio.durationMs));
        final energy = audio.samples.fold(0.0, (sum, s) => sum + s * s);
        expect(sqrt(energy / audio.samples.length), greaterThan(0.01));
        // Model chạy hàng giây; chạy nhầm ở isolate này thì vượt xa mức đây.
        expect(longestGap, lessThan(300));

        for (final (input, error) in [
          ('?!', isA<TtsNothingToReadException>()),
          ('Room 9', isA<TtsUnreadableWordsException>()),
          (List.filled(200, 'water').join(' '), isA<TtsTextTooLongException>()),
        ]) {
          await expectLater(
            engine.synthesize(input, voiceId: voice),
            throwsA(error),
          );
        }

        // Huỷ giữa bài: câu đang đọc trả về đủ, câu sau không chạy.
        final first = engine.synthesize('Good.', voiceId: voice, jobId: 'job');
        final second = expectLater(
          engine.synthesize(text, voiceId: voice, jobId: 'job'),
          throwsA(isA<TtsCancelledException>()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        engine.cancel('job');
        expect((await first).samples, isNotEmpty);
        await second;
      },
      skip: !hasPacks,
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }

  testWidgets(
    'trang /dev/tts đọc và phát được bằng model thật',
    (tester) async {
      final store = await openStore();
      await install(store, VoicePack.standard);
      await openApp(
        tester,
        ttsBackends: installedPackBackends(() async => store),
      );
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Thử giọng đọc'));
      await tester.tap(find.text('Thử giọng đọc'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đọc'));
      await waitFor(tester, find.textContaining('RTF'));
      final metrics = tester.widget<Text>(find.textContaining('RTF')).data!;
      final length = Duration(
        milliseconds: int.parse(
          RegExp(r'dài (\d+) ms').firstMatch(metrics)![1]!,
        ),
      );

      // Chứng minh trình phát của máy đã chạy hết câu, không chứng minh được
      // loa phát ra đúng nội dung.
      final player = ProviderScope.containerOf(tester.element(find.text('Đọc')))
          .read(pcmPlayerProvider);
      Future<void> until(bool Function() test, String what) async {
        final end = DateTime.now().add(const Duration(seconds: 20));
        while (!test()) {
          if (DateTime.now().isAfter(end)) fail('$what: ${player.position}');
          await tester.pump(const Duration(milliseconds: 20));
        }
      }

      await until(() => player.isPlaying, 'không phát');
      final start = player.position;
      await until(
        () => player.position > start + const Duration(milliseconds: 300),
        'vị trí phát không tiến',
      );
      await until(() => !player.isPlaying, 'không phát hết');
      expect(
        (player.position - length).inMilliseconds.abs(),
        lessThan(200),
        reason: '${player.position} so với $length',
      );
      // Phát lỗi thì dòng số đo bị thay bằng thông báo lỗi.
      expect(find.text(metrics), findsOneWidget);

      // Trang đã đóng mà còn gọi phát thì phải báo lỗi, không im lặng.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await expectLater(
        player.play(PcmAudio(Float32List(2400))),
        throwsException,
      );
    },
    skip: !hasPacks,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
