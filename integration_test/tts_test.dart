import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

void main() {
  initIntegrationTest();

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
        await installPack(store, pack);
        final resolve = installedPackBackends(() async => store);
        var resolved = Completer<void>();
        final engine = TtsEngine((voiceId) async {
          final spec = await resolve(voiceId);
          if (!resolved.isCompleted) resolved.complete();
          return spec;
        });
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
          ('你好', isA<TtsUnreadableWordsException>()),
        ]) {
          await expectLater(
            engine.synthesize(input, voiceId: voice),
            throwsA(error),
          );
        }

        // Từ lạ: câu vẫn đọc trọn và báo từ. Câu dài nhất của bài, đọc ra quá
        // giới hạn âm vị, không làm sập model.
        final strange = await engine.synthesize(
          'Hello, my name is Zorblax.',
          voiceId: voice,
        );
        expect(strange.unknownWords, ['Zorblax']);
        expect(strange.durationMs, greaterThan(1000));
        final long = splitSentences('W, ' * 200).first;
        expect(long.length, inInclusiveRange(390, maxSentenceLength));
        final spelled = await engine.synthesize(explain(long), voiceId: voice);
        expect(spelled.unknownWords, isEmpty);
        expect(spelled.durationMs, greaterThan(20000));

        // Huỷ giữa bài: câu đang đọc trả về đủ, câu sau không chạy.
        resolved = Completer<void>();
        final first = engine.synthesize('Good.', voiceId: voice, jobId: 'job');
        final second = expectLater(
          engine.synthesize(text, voiceId: voice, jobId: 'job'),
          throwsA(isA<TtsCancelledException>()),
        );
        // Model đã nạp, nên tìm xong gói là câu đầu được gửi đi đọc ngay. Chờ một
        // khoảng cố định thì hỏng khi máy ảo chậm.
        await resolved.future.timeout(const Duration(seconds: 30));
        await pumpEventQueue();
        engine.cancel('job');
        expect((await first).samples, isNotEmpty);
        await second;
      },
      skip: !hasModelPacks,
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }

  testWidgets(
    'trang /dev/textprep: xem bản chuẩn hoá và nghe thử bằng model thật',
    (tester) async {
      final store = await openStore();
      await installPack(store, VoicePack.standard);
      await openApp(
        tester,
        ttsBackends: installedPackBackends(() async => store),
      );
      await tester.tap(find.text('Cài đặt'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Thử chuẩn hoá văn bản'));
      await tester.tap(find.text('Thử chuẩn hoá văn bản'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'The tickets cost £12.50 and the show starts at 7:30pm.',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The tickets cost twelve pounds fifty and the show starts at seven '
          'thirty p.m.',
        ),
        findsOneWidget,
      );
      final player = ProviderScope.containerOf(
        tester.element(find.byType(TextField)),
      ).read(pcmPlayerProvider);
      await tester.tap(find.byTooltip('Nghe câu 1'));
      final end = DateTime.now().add(const Duration(seconds: 60));
      while (player.position < const Duration(seconds: 2)) {
        if (DateTime.now().isAfter(end)) fail('không phát: ${player.position}');
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
    skip: !hasModelPacks,
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets(
    'trang /dev/tts đọc và phát được bằng model thật',
    (tester) async {
      final store = await openStore();
      await installPack(store, VoicePack.standard);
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
    skip: !hasModelPacks,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
