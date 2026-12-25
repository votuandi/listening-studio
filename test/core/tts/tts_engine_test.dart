import 'dart:async';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_config.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';

import '../../support/fake_tts_backend.dart';

void main() {
  late ReceivePort port;
  late List<String> events;
  final waiting = <(String, Completer<void>)>[];

  setUp(() {
    port = ReceivePort();
    events = [];
    waiting.clear();
    port.listen((event) {
      events.add(event as String);
      waiting.removeWhere((entry) {
        if (entry.$1 != event) return false;
        entry.$2.complete();
        return true;
      });
    });
  });
  tearDown(() => port.close());

  /// Đợi [event] xảy ra (tính cả lần đã qua).
  Future<void> seen(String event) {
    if (events.contains(event)) return Future.value();
    final completer = Completer<void>();
    waiting.add((event, completer));
    return completer.future.timeout(const Duration(seconds: 10));
  }

  TtsEngine engineOf(
    FutureOr<TtsBackendSpec> Function(String voiceId) resolve, {
    Duration releaseAfter = ttsReleaseAfter,
    DateTime Function() now = DateTime.now,
  }) {
    final engine = TtsEngine(
      (voiceId) async => resolve(voiceId),
      releaseAfter: releaseAfter,
      now: now,
    );
    addTearDown(engine.close);
    return engine;
  }

  int count(String event) => events.where((e) => e == event).length;

  group('nạp và giữ model', () {
    test('lần đầu tự nạp, lần sau dùng lại', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      expect(events, isEmpty);
      await engine.synthesize('One.', voiceId: 'v');
      await engine.synthesize('Two.', voiceId: 'v');
      await seen('end Two.');
      expect(events, [
        'load fake',
        'start One.',
        'end One.',
        'start Two.',
        'end Two.',
      ]);
    });

    test('đổi sang giọng của model khác: giải phóng model cũ trước', () async {
      final engine = engineOf(
        (voice) => FakeTtsBackendSpec(port.sendPort, key: voice),
      );
      await engine.synthesize('One.', voiceId: 'a');
      await engine.synthesize('Two.', voiceId: 'b');
      await seen('load b');
      expect(events.indexOf('dispose a'), events.indexOf('load b') - 1);
    });

    test('nạp lỗi thì báo, lần sau nạp lại', () async {
      var broken = true;
      final engine = engineOf(
        (_) => FakeTtsBackendSpec(port.sendPort, failLoad: broken),
      );
      await expectLater(
        engine.synthesize('One.', voiceId: 'v'),
        throwsA(isA<TtsFailedException>()),
      );
      broken = false;
      await engine.synthesize('One.', voiceId: 'v');
      expect(count('load fake'), 2);
      expect(count('dispose fake'), 1);
    });

    test('isolate chết giữa câu thì báo lỗi, câu sau vẫn đọc được', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      final crash = engine.synthesize('crash', voiceId: 'v');
      final next = engine.synthesize('Next.', voiceId: 'v');
      await expectLater(crash, throwsA(isA<TtsFailedException>()));
      expect((await next).samples, fakeAudio('Next.').samples);
    });
  });

  group('app vào nền', () {
    test('hạn mặc định là 5 phút', () {
      expect(ttsReleaseAfter, const Duration(minutes: 5));
    });

    test('quá hạn thì giải phóng, gọi lại thì nạp lại', () async {
      final engine = engineOf(
        (_) => FakeTtsBackendSpec(port.sendPort),
        releaseAfter: const Duration(milliseconds: 50),
      );
      await engine.synthesize('One.', voiceId: 'v');
      engine.enterBackground();
      await seen('dispose fake');
      engine.enterForeground();
      await engine.synthesize('Two.', voiceId: 'v');
      expect(count('load fake'), 2);
    });

    test('quay lại trước hạn thì giữ model', () async {
      final engine = engineOf(
        (_) => FakeTtsBackendSpec(port.sendPort),
        releaseAfter: const Duration(milliseconds: 100),
      );
      await engine.synthesize('One.', voiceId: 'v');
      engine
        ..enterBackground()
        ..enterForeground();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(events, isNot(contains('dispose fake')));
    });

    // Đồng hồ giả chạy, Timer 5 phút thật thì không: giống app bị đóng băng.
    for (final (away, released) in [
      (const Duration(minutes: 4, seconds: 59), false),
      (const Duration(minutes: 5), true),
      (const Duration(hours: 2), true),
    ]) {
      test(
        'bị đóng băng ở nền $away: '
        '${released ? 'luôn giải phóng' : 'giữ model'} khi quay lại',
        () async {
          var now = DateTime(2026);
          final engine = engineOf(
            (_) => FakeTtsBackendSpec(port.sendPort),
            now: () => now,
          );
          await engine.synthesize('One.', voiceId: 'v');
          engine.enterBackground();
          now = now.add(away);
          engine.enterForeground();
          // Đọc ngay khi quay lại vẫn được, kể cả lúc model đang giải phóng.
          await engine.synthesize('Two.', voiceId: 'v');
          await seen('end Two.');
          expect(count('dispose fake'), released ? 1 : 0);
          expect(count('load fake'), released ? 2 : 1);
        },
      );
    }

    test(
      'hẹn giờ chạy trước rồi mới quay lại: cũng giải phóng đúng một lần',
      () async {
        var now = DateTime(2026);
        final engine = engineOf(
          (_) => FakeTtsBackendSpec(port.sendPort),
          releaseAfter: const Duration(milliseconds: 20),
          now: () => now,
        );
        await engine.synthesize('One.', voiceId: 'v');
        engine.enterBackground();
        await seen('dispose fake');
        now = now.add(const Duration(hours: 2));
        engine.enterForeground();
        await engine.synthesize('Two.', voiceId: 'v');
        await seen('end Two.');
        expect(count('dispose fake'), 1);
        expect(count('load fake'), 2);
      },
    );

    test('đang tạo bài thì không giải phóng giữa chừng', () async {
      final engine = engineOf(
        (_) => FakeTtsBackendSpec(
          port.sendPort,
          sentenceTime: const Duration(milliseconds: 80),
        ),
        releaseAfter: const Duration(milliseconds: 200),
      );
      engine.enterBackground();
      // Gửi lần lượt từng câu, tổng thời gian dài hơn hạn.
      for (var i = 0; i < 5; i++) {
        await engine.synthesize('S$i', voiceId: 'v');
      }
      expect(events, isNot(contains('dispose fake')));
      await seen('dispose fake');
      expect(count('load fake'), 1);
    });
  });

  group('hàng đợi', () {
    test('nghe thử chen lên trước bài đang tạo', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      final render = [
        for (var i = 0; i < 4; i++) engine.synthesize('R$i', voiceId: 'v'),
      ];
      await seen('start R0');
      final preview = engine.synthesize(
        'P',
        voiceId: 'v',
        priority: TtsPriority.preview,
      );
      await Future.wait([...render, preview]);
      await seen('end R3');
      expect(events.where((e) => e.startsWith('start')), [
        'start R0',
        'start P',
        'start R1',
        'start R2',
        'start R3',
      ]);
    });

    test('mỗi câu nhận đúng âm thanh của mình', () async {
      final engine = engineOf(
        (_) => FakeTtsBackendSpec(port.sendPort, sentenceTime: Duration.zero),
      );
      final texts = [for (var i = 1; i <= 50; i++) 'x' * i];
      final audios = await Future.wait([
        for (final text in texts) engine.synthesize(text, voiceId: 'v'),
      ]);
      expect(
        [for (final a in audios) a.samples.length],
        [for (final text in texts) text.length],
      );
    });
  });

  group('huỷ', () {
    test('dừng trước câu kế tiếp, câu đang đọc vẫn đủ', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      final results = <String, PcmAudio>{};
      final cancelled = <String>[];
      final job = [
        for (var i = 0; i < 50; i++)
          engine
              .synthesize('Sentence $i', voiceId: 'v', jobId: 'job')
              .then<void>(
                (audio) => results['Sentence $i'] = audio,
                onError: (Object error) {
                  expect(error, isA<TtsCancelledException>());
                  cancelled.add('Sentence $i');
                },
              ),
      ];
      final other = engine.synthesize('Other', voiceId: 'v', jobId: 'other');
      await seen('start Sentence 19');
      engine.cancel('job');
      await Future.wait(job);
      await other;

      expect(results.length, 20);
      expect(cancelled.length, 30);
      // Không có câu nào bị cắt: thứ ghi được vào cache luôn là câu đầy đủ.
      results.forEach((text, audio) {
        expect(audio.samples, fakeAudio(text).samples);
      });
      await seen('end Other');
      expect(events, isNot(contains('start Sentence 20')));
    });

    test('câu gửi sau khi huỷ cũng bị từ chối', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      await engine.synthesize('One.', voiceId: 'v', jobId: 'job');
      engine.cancel('job');
      await expectLater(
        engine.synthesize('Two.', voiceId: 'v', jobId: 'job'),
        throwsA(isA<TtsCancelledException>()),
      );
      await engine.synthesize('Three.', voiceId: 'v', jobId: 'new');
      expect(events, isNot(contains('start Two.')));
    });

    test('huỷ trong lúc nạp model thì không đọc câu nào', () async {
      final engine = engineOf(
        (_) => FakeTtsBackendSpec(
          port.sendPort,
          loadTime: const Duration(milliseconds: 100),
        ),
      );
      final first = engine.synthesize('One.', voiceId: 'v', jobId: 'job');
      final check = expectLater(first, throwsA(isA<TtsCancelledException>()));
      await seen('load fake');
      engine.cancel('job');
      await check;
      expect(events, isNot(contains('start One.')));
    });

    test('đóng engine: câu chờ báo huỷ, model được giải phóng', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      final first = engine.synthesize('One.', voiceId: 'v');
      final second = expectLater(
        engine.synthesize('Two.', voiceId: 'v'),
        throwsA(isA<TtsCancelledException>()),
      );
      await seen('start One.');
      await engine.close();
      await (first, second).wait;
      await seen('dispose fake');
      await expectLater(
        engine.synthesize('Three.', voiceId: 'v'),
        throwsA(isA<TtsCancelledException>()),
      );
    });
  });

  group('đầu vào sai', () {
    for (final text in ['', '  \n\t', '...', '&%\$ — !?', '🙂']) {
      test(
        '"${text.trim()}" báo không có gì để đọc, không nạp model',
        () async {
          final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
          await expectLater(
            engine.synthesize(text, voiceId: 'v'),
            throwsA(isA<TtsNothingToReadException>()),
          );
          expect(events, isEmpty);
        },
      );
    }

    test('backend ném lỗi thì engine vẫn chạy, lỗi không lộ văn bản', () async {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      Object? error;
      try {
        await engine.synthesize('throw Anna', voiceId: 'v');
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<TtsFailedException>());
      expect('$error', isNot(contains('Anna')));
      expect(
        '${const TtsUnreadableWordsException(['Anna'])}',
        isNot(contains('Anna')),
      );
      await engine.synthesize('Next.', voiceId: 'v');
      expect(count('load fake'), 1);
    });

    test('không có giọng thì báo đúng lỗi', () async {
      final engine = engineOf(
        (_) => throw const TtsVoiceUnavailableException(),
      );
      await expectLater(
        engine.synthesize('One.', voiceId: 'v'),
        throwsA(isA<TtsVoiceUnavailableException>()),
      );
    });

    test('tốc độ phải là số dương', () {
      final engine = engineOf((_) => FakeTtsBackendSpec(port.sendPort));
      for (final speed in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          engine.synthesize('One.', voiceId: 'v', speed: speed),
          throwsArgumentError,
        );
      }
    });
  });

  test('không chặn isolate chính trong lúc model chạy', () async {
    final engine = engineOf(
      (_) => FakeTtsBackendSpec(
        port.sendPort,
        sentenceTime: const Duration(milliseconds: 400),
      ),
    );
    await engine.synthesize('Warm up.', voiceId: 'v');
    var last = Duration.zero;
    var longest = Duration.zero;
    final watch = Stopwatch()..start();
    final ticker = Timer.periodic(const Duration(milliseconds: 5), (_) {
      final now = watch.elapsed;
      longest = Duration(
        microseconds: max(longest.inMicroseconds, (now - last).inMicroseconds),
      );
      last = now;
    });
    await engine.synthesize('One.', voiceId: 'v');
    ticker.cancel();
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(400));
    // Nếu model chạy ở isolate này thì khoảng trống là 400 ms.
    expect(longest, lessThan(const Duration(milliseconds: 200)));
  });

  test('thời lượng tính theo 24 kHz', () {
    expect(PcmAudio.sampleRate, 24000);
    expect(fakeAudio('x' * 24000).durationMs, 1000);
    expect(fakeAudio('x' * 36).durationMs, 2);
  });

  group('gói giọng bị gỡ', () {
    /// Gói còn trên máy; giọng trùng tên gói.
    late Set<String> packs;
    late TtsEngine engine;
    setUp(() {
      packs = {'a', 'b'};
      engine = engineOf((voice) {
        if (!packs.contains(voice)) throw const TtsVoiceUnavailableException();
        return FakeTtsBackendSpec(
          port.sendPort,
          key: voice,
          loadTime: const Duration(milliseconds: 100),
          sentenceTime: const Duration(milliseconds: 100),
        );
      });
    });

    test('model đang rảnh được trả ngay, đọc tiếp báo thiếu gói', () async {
      await engine.synthesize('One.', voiceId: 'a');
      packs.remove('a');
      await engine.releaseRemoved();
      await seen('dispose a');
      await expectLater(
        engine.synthesize('Two.', voiceId: 'a'),
        throwsA(isA<TtsVoiceUnavailableException>()),
      );
      expect(count('load a'), 1);
    });

    for (final during in ['load a', 'start One.']) {
      test('gỡ lúc "$during": câu đang đọc vẫn đủ, câu sau báo thiếu, xong mới '
          'trả model', () async {
        final first = engine.synthesize('One.', voiceId: 'a');
        final second = expectLater(
          engine.synthesize('Two.', voiceId: 'a'),
          throwsA(isA<TtsVoiceUnavailableException>()),
        );
        await seen(during);
        packs.remove('a');
        await engine.releaseRemoved();
        await pumpEventQueue();
        expect(events, ['load a', 'start One.', 'end One.', 'dispose a']);
        expect((await first).samples, fakeAudio('One.').samples);
        await second;
      });
    }

    test('gỡ gói khác: model đang dùng không bị nạp lại', () async {
      await engine.synthesize('One.', voiceId: 'a');
      packs.remove('b');
      await engine.releaseRemoved();
      await engine.synthesize('Two.', voiceId: 'a');
      expect(count('load a'), 1);
      expect(count('dispose a'), 0);
    });

    test('câu của gói còn lại đang chờ vẫn được đọc', () async {
      final first = engine.synthesize('One.', voiceId: 'a');
      final second = engine.synthesize('Two.', voiceId: 'b');
      await seen('start One.');
      packs.remove('a');
      await engine.releaseRemoved();
      await seen('dispose a');
      await first;
      expect((await second).samples, fakeAudio('Two.').samples);
      expect(count('dispose b'), 0);
    });
  });
}
