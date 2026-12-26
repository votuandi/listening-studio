import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/sentence_audio.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/repositories/audio_cache_repository.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:text_prep/text_prep.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/patience.dart';
import '../../support/test_database.dart';

final _emma = findTtsVoice('bf_emma')!;
final _george = findTtsVoice('bm_george')!;
final _luna = findTtsVoice('expr-voice-3-f')!;

/// Engine thật với backend giả chạy trong isolate, cache thật trên đĩa.
void main() {
  late AudioCacheRepository entries;
  late _TrackedCacheStore cache;
  late TtsEngine engine;
  late SentenceAudio sentences;
  late List<String> events;
  late Map<VoicePack, String> versions;

  /// Các câu model đã đọc, theo thứ tự.
  List<String> read() => [
    for (final event in events)
      if (event.startsWith('start ')) event.substring(6),
  ];

  setUp(() {
    final root = Directory.systemTemp.createTempSync('ls_sentence_');
    addTearDown(() => root.deleteSync(recursive: true));
    final db = openTestDatabase();
    addTearDown(db.close);
    entries = AudioCacheRepository(db);
    final store = cache = _TrackedCacheStore(
      Directory('${root.path}/cache'),
      entries,
    );
    // `SentenceAudio` ghi cache mà không chờ: đợi ghi xong rồi mới đóng DB và
    // xoá thư mục.
    addTearDown(() async {
      await pumpEventQueue();
      await store.settled();
    });
    events = [];
    final port = ReceivePort()..listen((event) => events.add(event as String));
    addTearDown(port.close);
    engine = TtsEngine((_) async => FakeTtsBackendSpec(port.sendPort));
    addTearDown(engine.close);
    versions = {VoicePack.standard: '1', VoicePack.light: '1'};
    sentences = SentenceAudio(
      engine: engine,
      openCache: () async => cache,
      modelVersion: (pack) => versions[pack],
    );
  });

  /// Đợi [count] câu nằm trong cache và ghi xong hẳn: dòng trong bảng có trước
  /// khi dọn cache xong, trong lúc đó câu vẫn được lấy từ bộ nhớ.
  Future<void> cached(int count) async {
    for (final patience = Patience(); !patience.isOver;) {
      if ((await entries.getAll()).length == count) {
        await cache.settled();
        return pumpEventQueue();
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('cache không có đủ $count câu');
  }

  /// Đợi model bắt đầu đọc [text].
  Future<void> started(String text) async {
    for (final patience = Patience(); !patience.isOver;) {
      if (read().contains(text)) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('model chưa đọc');
  }

  test(
    'câu đã có trong cache thì không đọc lại, kể cả sau khi mở lại app',
    () async {
      final first = await sentences.load(
        readSentence('Room 5 costs £2.50.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await cached(1);
      // Model nhận bản đọc của TextPrep.
      expect(read(), ['Room five costs two pounds fifty.']);

      final reopened = SentenceAudio(
        engine: engine,
        openCache: () async => cache,
        modelVersion: (pack) => versions[pack],
      );
      for (final service in [sentences, reopened]) {
        final again = await service.load(
          readSentence('Room 5 costs £2.50.'),
          voice: _emma,
          speed: normalSpeed,
        );
        expect(again.samples, hasLength(first.samples.length));
      }
      expect(read(), hasLength(1));
    },
  );

  test(
    'đổi chữ, giọng, tốc độ, gói hoặc phiên bản thì đọc lại đúng câu đó',
    () async {
      await sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await sentences.load(
        readSentence('Two.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await cached(2);
      await sentences.load(
        readSentence('One!'),
        voice: _emma,
        speed: normalSpeed,
      );
      await sentences.load(
        readSentence('One.'),
        voice: _george,
        speed: normalSpeed,
      );
      await sentences.load(readSentence('One.'), voice: _emma, speed: 90);
      await sentences.load(
        readSentence('One.'),
        voice: _luna,
        speed: normalSpeed,
      );
      versions[VoicePack.standard] = '2';
      await sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await cached(7);
      expect(read(), ['One.', 'Two.', 'One!', 'One.', 'One.', 'One.', 'One.']);

      versions[VoicePack.standard] = '1';
      await sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await sentences.load(
        readSentence('Two.'),
        voice: _emma,
        speed: normalSpeed,
      );
      expect(read(), hasLength(7));
    },
  );

  test('nghe thử chen lên trước bài đang tạo ở nền', () async {
    final render = [
      for (final text in ['One.', 'Two.', 'Three.', 'Four.', 'Five.'])
        sentences.load(
          readSentence(text),
          voice: _emma,
          speed: normalSpeed,
          jobId: 'render',
        ),
    ];
    await started('One.');
    await sentences.load(
      readSentence('Listen.'),
      voice: _george,
      speed: normalSpeed,
      jobId: 'preview',
      priority: TtsPriority.preview,
    );
    expect(read().take(2), ['One.', 'Listen.']);
    expect(read(), isNot(contains('Five.')));

    // Bài ở nền vẫn tạo đủ, đúng thứ tự.
    await Future.wait(render);
    expect(read(), ['One.', 'Listen.', 'Two.', 'Three.', 'Four.', 'Five.']);
  });

  test(
    'nghe thử đúng câu bài ở nền còn đang xếp hàng thì không chờ bài đó',
    () async {
      final render = [
        for (final text in ['One.', 'Two.', 'Three.'])
          sentences.load(
            readSentence(text),
            voice: _emma,
            speed: normalSpeed,
            jobId: 'render',
          ),
      ];
      await started('One.');
      await sentences.load(
        readSentence('Three.'),
        voice: _emma,
        speed: normalSpeed,
        jobId: 'preview',
        priority: TtsPriority.preview,
      );
      expect(read().take(2), ['One.', 'Three.']);
      await Future.wait(render);
      await cached(3);
    },
  );

  test('câu bị huỷ khi còn chờ thì không đọc, không vào cache', () async {
    final first = sentences.load(
      readSentence('One.'),
      voice: _emma,
      speed: normalSpeed,
      jobId: 'a',
    );
    final second = sentences.load(
      readSentence('Two.'),
      voice: _emma,
      speed: normalSpeed,
      jobId: 'b',
    );
    await started('One.');
    engine.cancel('a');
    engine.cancel('b');
    await expectLater(second, throwsA(isA<TtsCancelledException>()));
    // Câu đang đọc dở vẫn đọc trọn nên vẫn dùng lại được.
    await first;
    await cached(1);
    expect(read(), ['One.']);
    await sentences.load(
      readSentence('One.'),
      voice: _emma,
      speed: normalSpeed,
    );
    expect(read(), ['One.']);
  });

  test(
    'bấm lại khi lần trước còn đang đọc hoặc vừa bị huỷ: đọc một lần',
    () async {
      const preview = TtsPriority.preview;
      Future<PcmAudio> press(String text, String job) => sentences.load(
        readSentence(text),
        voice: _emma,
        speed: normalSpeed,
        jobId: job,
        priority: preview,
      );

      final reading = press('One.', 'a');
      await started('One.');
      engine.cancel('a');
      await Future.wait([reading, press('One.', 'b')]);
      expect(read(), ['One.']);

      // Lần trước bị huỷ khi còn chờ: lần sau tự đọc.
      final blocker = press('Two.', 'c');
      await started('Two.');
      final waiting = expectLater(
        press('Three.', 'd'),
        throwsA(isA<TtsCancelledException>()),
      );
      await pumpEventQueue();
      final again = press('Three.', 'e');
      await pumpEventQueue();
      engine.cancel('d');
      await Future.wait([blocker, waiting, again]);
      expect(read(), ['One.', 'Two.', 'Three.']);
    },
  );

  test('lỗi đọc không vào cache, lần sau đọc lại', () async {
    for (var i = 1; i <= 2; i++) {
      await expectLater(
        sentences.load(readSentence('throw'), voice: _emma, speed: normalSpeed),
        throwsA(isA<TtsFailedException>()),
      );
      expect(read(), hasLength(i));
    }
    await expectLater(
      sentences.load(readSentence('?!'), voice: _emma, speed: normalSpeed),
      throwsA(isA<TtsNothingToReadException>()),
    );
    expect(await entries.getAll(), isEmpty);
  });

  test(
    'gói chưa cài thì báo lỗi; gói đổi bản giữa chừng thì không ghi',
    () async {
      versions.remove(VoicePack.light);
      await expectLater(
        sentences.load(readSentence('One.'), voice: _luna, speed: normalSpeed),
        throwsA(isA<TtsVoiceUnavailableException>()),
      );
      final audio = sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      versions[VoicePack.standard] = '2';
      await audio;
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await entries.getAll(), isEmpty);
    },
  );

  test('tệp cache hỏng thì đọc lại và ghi lại', () async {
    await sentences.load(
      readSentence('One.'),
      voice: _emma,
      speed: normalSpeed,
    );
    await cached(1);
    final file = cache.directory.listSync().single as File;
    file.writeAsBytesSync([1, 2, 3]);
    final audio = await sentences.load(
      readSentence('One.'),
      voice: _emma,
      speed: normalSpeed,
    );
    expect(audio.samples, hasLength(4));
    expect(read(), ['One.', 'One.']);
    await cached(1);
    await sentences.load(
      readSentence('One.'),
      voice: _emma,
      speed: normalSpeed,
    );
    expect(read(), hasLength(2));
  });

  test(
    'nâng phiên bản: không phát bản cũ, tệp cũ còn cho tới khi thiếu chỗ thì '
    'ra trước',
    () async {
      await sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await cached(1);
      final old = (await entries.getAll()).single.hash;
      File('${cache.directory.path}/$old.wav')
          .setLastModifiedSync(DateTime(2020));
      versions[VoicePack.standard] = '2';
      await sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      await cached(2);
      expect(read(), ['One.', 'One.']);

      final full = await cache.size();
      final limited = AudioCacheStore(
        cache.directory,
        entries,
        limit: full - 1,
      );
      await limited.trim();
      final left = (await entries.getAll()).single.hash;
      expect(left, isNot(old));
      await sentences.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      );
      expect(read(), hasLength(2));
    },
  );

  test('không mở được cache thì vẫn đọc', () async {
    final service = SentenceAudio(
      engine: engine,
      openCache: () => throw const FileSystemException('đầy'),
      modelVersion: (pack) => versions[pack],
    );
    expect(
      (await service.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      )).samples,
      hasLength(4),
    );
    expect(
      (await service.load(
        readSentence('One.'),
        voice: _emma,
        speed: normalSpeed,
      )).samples,
      hasLength(4),
    );
    (await service.hold(['a']))();
  });

  test('mỗi nấc tốc độ một khoá; 1.0x vẫn là khoá của các câu đã có trong máy '
      'trước khi chỉnh được tốc độ', () {
    final keys = {
      for (var speed = minSpeed; speed <= maxSpeed; speed += speedStep)
        speed: sentences.keyOf('One.', voice: _emma, speed: speed)!,
    };
    expect(keys.values.toSet(), hasLength(keys.length));
    expect(
      keys[normalSpeed],
      audioCacheKey(
        spokenText: 'One.',
        voiceId: _emma.id,
        speed: 1,
        modelId: VoicePack.standard.modelId,
        modelVersion: versions[VoicePack.standard]!,
      ),
    );
  });

  group('câu có tag', () {
    test(
      'đọc từng phần, lưu cache theo phần, nối với đúng khoảng lặng',
      () async {
        final sentence = readSentence('I am {spell:ANNA}[pause 1] ok');
        final audio = await sentences.load(
          sentence,
          voice: _emma,
          speed: normalSpeed,
        );
        expect(read(), ['I am', 'A.', 'double N.', 'ok']);
        // Ba nhịp 0,3 giây và một khoảng nghỉ 1 giây; phần tiếng rất ngắn.
        expect(audio.samples.length, inInclusiveRange(3 * 7200 + 24000, 45700));
        expect(
          sentences.keysOf(sentence, voice: _emma, speed: normalSpeed),
          hasLength(5),
        );
        await cached(4);
        // Chữ "A" và "ok" đã có sẵn cho câu khác.
        await sentences.load(
          readSentence('{spell:AB} ok'),
          voice: _emma,
          speed: normalSpeed,
        );
        expect(read().skip(4), ['B.']);
      },
    );
  });

  group('readParts', () {
    const word = TtsUnreadableWordsException(['漢']);
    Future<PcmAudio> of(String text, Set<String> broken) => readParts(
      readSentence(text),
      (part) async => broken.contains(part) ? throw word : fakeAudio(part),
    );

    test('phần không đọc được thì bỏ, báo từ lạ và giữ khoảng nghỉ', () async {
      final audio = await of('Hi [pause 1] 漢 [pause 1] ok', {'漢'});
      expect(audio.unknownWords, ['漢']);
      expect(audio.samples.length, inInclusiveRange(48000, 48100));
    });

    test('ghép ngoài main isolate', () async {
      // Quét chừng này mẫu mất lâu hơn hẳn một khung hình.
      final clip = PcmAudio(Float32List(6000000)..fillRange(0, 6000000, 0.1));
      final sentence = readSentence('One [pause 60] two [pause 60] three');
      final watch = Stopwatch()..start();
      joinClips([
        for (var i = 0; i < 3; i++)
          (silence: samplesOf(sentence.parts[i].before), samples: clip.samples),
      ], PcmAudio.sampleRate);
      final joining = watch.elapsed;

      var longest = Duration.zero;
      var last = watch.elapsed;
      void tick() {
        final now = watch.elapsed;
        if (now - last > longest) longest = now - last;
        last = now;
      }

      final timer = Timer.periodic(Duration.zero, (_) => tick());
      final audio = await readParts(
        sentence,
        (_) async => clip,
        before: const Duration(seconds: 60),
      );
      tick();
      timer.cancel();
      expect(audio.samples.length, 3 * 6000000 + 3 * 60 * 24000);
      debugPrint(
        'join: ${joining.inMilliseconds} ms, '
        'longest_main_gap: ${longest.inMilliseconds} ms',
      );
      expect(longest, lessThan(joining * 0.6));
    });

    test('chỉ một phần mà có khoảng nghỉ phía trước thì chèn đủ mẫu', () async {
      final plain = await of('Hi', {});
      final audio = await readParts(
        readSentence('Hi'),
        (part) async => fakeAudio(part),
        before: const Duration(seconds: 2),
      );
      expect(audio.samples.length, plain.samples.length + 48000);
      expect(audio.samples.take(48000), everyElement(0));
      expect(audio.samples.sublist(48000), plain.samples);
    });

    test('không phần nào đọc được thì báo lỗi', () async {
      await expectLater(of('漢 [pause 1] 漢', {'漢'}), throwsA(word));
      await expectLater(
        of('[pause 1]', {}),
        throwsA(isA<TtsNothingToReadException>()),
      );
    });
  });
}

/// Nhớ các lần ghi để test đợi được.
class _TrackedCacheStore extends AudioCacheStore {
  _TrackedCacheStore(super.directory, super._entries);

  final _writes = <Future<void>>[];

  Future<void> settled() async {
    for (final write in _writes) {
      await write.catchError((Object _) {});
    }
  }

  @override
  Future<void> write(String hash, PcmAudio audio, {required String modelId}) {
    final write = super.write(hash, audio, modelId: modelId);
    _writes.add(write);
    return write;
  }
}
