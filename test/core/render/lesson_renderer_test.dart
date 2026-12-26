import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/sentence_audio.dart';
import 'package:listening_studio/core/render/lesson_renderer.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/audio_cache_repository.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/pronunciation_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/exam_settings.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/project_summary.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:text_prep/text_prep.dart' hide Pronunciation;

import '../../support/fake_render.dart';
import '../../support/test_database.dart';

const _sentencePause = 9600; // 0,4 giây ở 24 kHz
const _turnPause = 19200; // 0,8 giây

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late ProjectAudioRepository audios;
  late ProjectAudioStore store;
  late FakeRenderEngine engine;
  late MemoryAudioCache cache;
  late Map<VoicePack, String> versions;
  late List<RenderProgress> progress;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    segments = SegmentRepository(db);
    audios = ProjectAudioRepository(db);
    store = temporaryAudioStore();
    engine = FakeRenderEngine();
    cache = MemoryAudioCache();
    versions = {VoicePack.standard: '1'};
    progress = [];
  });

  Future<int> dialogue(List<String> lines) async {
    final project = await ProjectRepository(db).create(
      title: 'Hotel',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    final characters = CharacterRepository(db);
    final cast = [
      for (var i = 0; i < 2; i++)
        await characters.create(projectId: project.id),
    ];
    for (final (i, line) in lines.indexed) {
      await segments.create(
        projectId: project.id,
        characterId: cast[i % 2].id,
        content: line,
      );
    }
    return project.id;
  }

  var jobs = 0;
  Future<void> render(
    int id, {
    RenderControl? control,
    AudioCacheStore? on,
  }) async {
    final script = (await audios.readScript(id, VoicePack.standard))!;
    await LessonRenderer(
      sentences: SentenceAudio(
        engine: engine,
        openCache: () async => on ?? cache,
        modelVersion: (pack) => versions[pack],
      ),
      audios: audios,
      store: store,
    ).render(
      script,
      control: control ?? RenderControl('test-${jobs++}'),
      onProgress: progress.add,
    );
  }

  Future<(Uint8List, Timeline)> result(int id) async {
    final directory = (await audios.find(id))!.directory;
    return (
      File(store.wavPath(directory)).readAsBytesSync(),
      (await store.readTimeline(directory))!,
    );
  }

  test('WAV 16-bit 24 kHz mono khớp từng mẫu với timeline: đủ câu, đúng thứ '
      'tự, khoảng lặng đúng chỗ, chữ gốc', () async {
    final id = await dialogue(['Room 5 is free. Great!', 'Thanks.']);
    engine.unknownWords['Thanks.'] = ['Thanks'];
    await render(id);
    final (wav, timeline) = await result(id);

    // Bản đọc dài 18 và 6 ký tự, rồi 7.
    expect(engine.read, ['Room five is free.', 'Great!', 'Thanks.']);
    expect(
      [
        for (final s in timeline.sentences)
          (s.text, s.startSample, s.endSample, s.unknownWords.join()),
      ],
      [
        ('Room 5 is free.', 0, 18, ''),
        ('Great!', 18 + _sentencePause, 24 + _sentencePause, ''),
        (
          'Thanks.',
          24 + _sentencePause + _turnPause,
          31 + _sentencePause + _turnPause,
          'Thanks',
        ),
      ],
    );
    final count = 31 + _sentencePause + _turnPause;
    expect(timeline.sampleCount, count);
    expect(
      [for (final s in timeline.sentences) s.segmentId],
      [
        for (final (i, s) in (await segments.getByProject(id)).indexed)
          for (var n = 0; n < 2 - i; n++) s.id,
      ],
    );

    final bytes = ByteData.sublistView(wav);
    expect(wav, hasLength(44 + count * 2));
    expect(String.fromCharCodes(wav, 0, 4), 'RIFF');
    expect(bytes.getUint32(4, Endian.little), wav.length - 8);
    expect(bytes.getUint16(20, Endian.little), 1); // PCM
    expect(bytes.getUint16(22, Endian.little), 1); // mono
    expect(bytes.getUint32(24, Endian.little), 24000);
    expect(bytes.getUint16(34, Endian.little), 16);
    expect(bytes.getUint32(40, Endian.little), count * 2);
    // Mẫu thứ i của mỗi câu là i/1000, còn lại là im lặng.
    final expected = Int16List(count);
    for (final s in timeline.sentences) {
      for (var i = s.startSample; i < s.endSample; i++) {
        expected[i] = ((i - s.startSample) / 1000 * 32767).round();
      }
    }
    final actual = [
      for (var i = 0; i < count; i++) bytes.getInt16(44 + i * 2, Endian.little),
    ];
    for (var i = 0; i < count; i++) {
      if ((actual[i] - expected[i]).abs() > 1) {
        fail('mẫu $i là ${actual[i]}, phải là ${expected[i]}');
      }
    }
    expect(
      (await audios.find(id))!.durationMs,
      timeline.duration.inMilliseconds,
    );
  });

  test(
    'câu chỉ có dấu câu: vẫn trong timeline, không đọc, không thêm lặng',
    () async {
      final id = await dialogue(['Hi.', '...', 'Bye.']);
      await render(id);
      final (_, timeline) = await result(id);
      expect(engine.read, ['Hi.', 'Bye.']);
      expect(
        [for (final s in timeline.sentences) s.text],
        ['Hi.', '...', 'Bye.'],
      );
      expect(
        timeline.sentences[1].startSample,
        timeline.sentences[1].endSample,
      );
      expect(timeline.sampleCount, 3 + _turnPause + 4);
      expect(progress.last.total, 3);
    },
  );

  test('bài không có chữ nào để đọc thì báo, không để lại tệp', () async {
    for (final lines in [
      <String>[],
      ['...', '?!'],
    ]) {
      final id = await dialogue(lines);
      await expectLater(
        render(id),
        throwsA(isA<RenderNothingToReadException>()),
      );
      expect(await audios.find(id), isNull);
    }
    expect(storedAudio(store), isEmpty);
  });

  test('tiến độ đi từ chuẩn hoá, qua từng câu, tới lưu', () async {
    await render(await dialogue(['One. Two.', 'Three.', 'Four.']));
    expect(progress.first.stage, RenderStage.preparing);
    expect(
      [
        for (final p in progress)
          if (p.stage == RenderStage.reading) (p.current, p.percent, p.text),
      ],
      [(1, 0, 'One.'), (2, 25, 'Two.'), (3, 50, 'Three.'), (4, 75, 'Four.')],
    );
    expect(progress.last.stage, RenderStage.saving);
    expect((progress.last.current, progress.last.percent), (4, 100));
  });

  test('huỷ giữa chừng: câu đã đọc còn trong cache, lần sau chỉ đọc câu thiếu, '
      'kể cả câu đang đọc dở', () async {
    final id = await dialogue(['One.', 'Two.', 'Three.', 'Four.']);
    engine.hold.add('Three.');
    final control = RenderControl('cancel');
    final job = expectLater(
      render(id, control: control),
      throwsA(isA<RenderCancelledException>()),
    );
    await until(() => engine.isReading('Three.'));
    control.cancel();
    await job; // Không đợi câu đang đọc.
    expect(await audios.find(id), isNull);
    expect(storedAudio(store), isEmpty);
    engine.release('Three.');
    await until(() => cache.entries.length == 3);

    engine.read.clear();
    await render(id);
    expect(engine.read, ['Four.']);
    final (_, timeline) = await result(id);
    expect(timeline.sentences, hasLength(4));
  });

  test('câu lỗi thử lại đúng một lần', () async {
    final id = await dialogue(['One.', 'Two.']);
    engine.errors['Two.'] = [const TtsFailedException('hỏng')];
    await render(id);
    expect(engine.read, ['One.', 'Two.', 'Two.']);
    expect((await result(id)).$2.sentences, hasLength(2));
  });

  test(
    'vẫn lỗi thì dừng, báo số câu, lượt và nội dung; bản cũ còn nguyên',
    () async {
      final id = await dialogue(['One. Two.', 'Room 5.', 'Four.']);
      await render(id);
      final before = await audios.find(id);
      final (wav, _) = await result(id);
      cache.entries.clear();
      engine.read.clear();
      engine.errors['Room five.'] = [
        const TtsFailedException('hỏng'),
        const TtsFailedException('hỏng'),
      ];
      await expectLater(
        render(id),
        throwsA(
          isA<RenderSentenceException>()
              .having((e) => e.number, 'number', 3)
              .having((e) => e.turn, 'turn', 2)
              .having((e) => e.text, 'text', 'Room 5.')
              // Lỗi có thể vào log.
              .having((e) => '$e', 'toString', isNot(contains('Room'))),
        ),
      );
      expect(engine.read, ['One.', 'Two.', 'Room five.', 'Room five.']);
      expect(await audios.find(id), before);
      expect((await result(id)).$1, wav);
      expect(storedAudio(store), [before!.directory]);
    },
  );

  test(
    'tạo lại: đúng một bản trên máy; dọn cả bản dở của lần app bị tắt',
    () async {
      final id = await dialogue(['One.']);
      await render(id);
      final old = (await audios.find(id))!.directory;
      Directory('${store.root.path}/9-1.tmp').createSync();
      await segments.setContent(
        (await segments.getByProject(id)).single.id,
        'Two.',
      );
      await render(id);
      final now = (await audios.find(id))!.directory;
      expect(now, isNot(old));
      expect(storedAudio(store), [now]);
    },
  );

  test('xoá bài giữa chừng: dừng, không để lại tệp', () async {
    final id = await dialogue(['One.', 'Two.']);
    engine.hold.add('One.');
    final job = expectLater(
      render(id),
      throwsA(isA<RenderCancelledException>()),
    );
    await until(() => engine.isReading('One.'));
    await ProjectRepository(db).delete(id);
    engine.release('One.');
    await job;
    expect(engine.read, ['One.']);
    expect(storedAudio(store), isEmpty);
  });

  test('xoá gói giọng giữa chừng: báo không có giọng', () async {
    final id = await dialogue(['One.', 'Two.']);
    engine.hold.add('One.');
    // Engine bỏ câu đang chờ khi gói bị xoá.
    engine.errors['One.'] = [const TtsCancelledException()];
    final job = expectLater(render(id), throwsA(isA<RenderNoVoiceException>()));
    await until(() => engine.isReading('One.'));
    versions.clear();
    engine.release('One.');
    await job;
    expect(storedAudio(store), isEmpty);
  });

  test('không ghi được tệp thì báo không lưu được', () async {
    final id = await dialogue(['One.']);
    File(store.root.path).createSync(recursive: true);
    await expectLater(render(id), throwsA(isA<RenderNotSavedException>()));
  });

  test('tạm dừng thì không đọc câu kế tiếp cho đến khi chạy tiếp', () async {
    final id = await dialogue(['One.', 'Two.']);
    engine.hold.add('One.');
    final control = RenderControl('pause');
    final job = render(id, control: control);
    await until(() => engine.isReading('One.'));
    control.pause();
    engine.release('One.');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(engine.read, ['One.']);
    control.resume();
    await job;
    expect(engine.read, ['One.', 'Two.']);

    // Huỷ được cả khi đang tạm dừng.
    final paused = RenderControl('pause-cancel')..pause();
    final cancelled = expectLater(
      render(id, control: paused),
      throwsA(isA<RenderCancelledException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    paused.cancel();
    await cancelled;
  });

  test(
    'ước tính chỉ theo câu model phải đọc, câu lấy từ cache không làm lệch',
    () async {
      final id = await dialogue(['One.', 'Two.', 'Three.', 'Four.', 'Five.']);
      await render(id);
      // Hai câu đầu còn trong cache, ba câu sau phải đọc.
      final kept = cache.entries.entries.take(2).toList();
      cache.entries
        ..clear()
        ..addEntries(kept);
      progress.clear();
      engine.hold.addAll(['Three.', 'Four.', 'Five.']);
      final job = render(id);
      for (final text in ['Three.', 'Four.', 'Five.']) {
        await until(() => engine.isReading(text));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        engine.release(text);
      }
      await job;
      final left = [
        for (final p in progress)
          if (p.stage == RenderStage.reading) p.remaining,
      ];
      expect(left.take(3), [null, null, null]);
      // Sau "Three." (6 ký tự) còn 10 ký tự: khoảng 100 ms.
      expect(left[3]!.inMilliseconds, inInclusiveRange(90, 400));
      expect(left[4]!, lessThan(left[3]!));

      // Cả bài đã có trong cache.
      progress.clear();
      await render(id);
      expect(progress[1].remaining, Duration.zero);
    },
  );

  group('cache thật trên đĩa', () {
    late AudioCacheStore disk;
    late List<String> logs;

    AudioCacheStore open({int limit = AudioCacheStore.defaultLimit}) =>
        AudioCacheStore(disk.directory, AudioCacheRepository(db), limit: limit);

    setUp(() {
      final root = Directory.systemTemp.createTempSync('ls_render_cache_');
      addTearDown(() => root.deleteSync(recursive: true));
      disk = AudioCacheStore(
        Directory('${root.path}/audio_cache'),
        AudioCacheRepository(db),
      );
      logs = [];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message!);
      addTearDown(() => debugPrint = original);
    });

    Future<void> renderOn(AudioCacheStore cache, int id) async {
      engine.read.clear();
      progress.clear();
      logs.clear();
      await render(id, on: cache);
      // Câu cuối ghi vào cache sau khi đã trả âm thanh; `size` xếp sau nó.
      await cache.size();
    }

    int? regenerated() => progress.last.regenerated;

    test('bài 24 lượt, sửa một lượt: model chỉ đọc một câu', () async {
      final id = await dialogue([
        for (var i = 1; i <= 24; i++) 'This is turn $i.',
      ]);
      await renderOn(disk, id);
      expect(engine.read, hasLength(24));
      expect(logs, ['render: 24 sentences, 24 synthesized']);
      // Lần đầu chưa có gì để "tạo lại".
      expect(regenerated(), isNull);

      final turns = await segments.getByProject(id);
      await segments.setContent(turns[9].id, 'Something new.');
      await renderOn(disk, id);
      expect(engine.read, ['Something new.']);
      expect(logs, ['render: 24 sentences, 1 synthesized']);
      expect(regenerated(), 1);
      expect(
        progress
            .where((p) => p.stage == RenderStage.reading)
            .map((p) => p.regenerated)
            .toSet(),
        {1},
      );
      expect((await result(id)).$2.sentences[9].text, 'Something new.');

      await renderOn(disk, id);
      expect(engine.read, isEmpty);
      expect(regenerated(), isNull);
    });

    test('lượt nhiều câu: chỉ đọc lại câu bị sửa', () async {
      final id = await dialogue(['One. Two. Three.', 'Four.']);
      await renderOn(disk, id);
      final turns = await segments.getByProject(id);
      await segments.setContent(turns.first.id, 'One. Two! Three.');
      await renderOn(disk, id);
      expect(engine.read, ['Two!']);
    });

    test('hai câu giống hệt cùng giọng chỉ đọc một lần', () async {
      final id = await dialogue(['Yes. Yes.', 'Yes.', 'Yes.', 'No.']);
      await renderOn(disk, id);
      // Hai nhân vật, hai giọng.
      expect(engine.read, ['Yes.', 'Yes.', 'No.']);
      expect((await result(id)).$2.sentences, hasLength(5));
    });

    test('hệ điều hành xoá tệp cache: báo và đọc lại đúng số câu', () async {
      final id = await dialogue(['One.', 'Two.', 'Three.']);
      await renderOn(disk, id);
      disk.directory.deleteSync(recursive: true);
      await renderOn(disk, id);
      expect(engine.read, ['One.', 'Two.', 'Three.']);
      expect(regenerated(), 3);
    });

    test('tệp cache bị hỏng cũng được tính vào số câu tạo lại', () async {
      final id = await dialogue(['One.', 'Two.', 'Three.']);
      await renderOn(disk, id);
      final file = disk.directory.listSync().whereType<File>().first;
      file.writeAsBytesSync(file.readAsBytesSync().sublist(0, 50));
      await renderOn(disk, id);
      expect(engine.read, hasLength(1));
      expect(regenerated(), 1);
    });

    test('bài lớn hơn giới hạn vẫn tạo xong; câu đã có mà bài sẽ ghép ở cuối '
        'không bị xoá; xong thì dọn về giới hạn', () async {
      final id = await dialogue(['Last one.']);
      await renderOn(disk, id);
      final oldest = disk.directory.listSync().single as File
        ..setLastModifiedSync(DateTime(2020));
      final last = (await segments.getByProject(id)).single;
      await segments.setContent(last.id, 'First. Second. Third. Last one.');

      final small = open(limit: oldest.lengthSync() + 60);
      await renderOn(small, id);
      expect(engine.read, ['First.', 'Second.', 'Third.']);
      expect((await result(id)).$2.sentences, hasLength(4));
      expect(await small.size(), lessThanOrEqualTo(small.limit));
    });

    test('huỷ giữa chừng thì thả các câu đang giữ', () async {
      final id = await dialogue(['One.', 'Two.']);
      final small = open(limit: 50);
      engine.hold.add('Two.');
      final control = RenderControl('cancel-hold');
      final job = expectLater(
        render(id, control: control, on: small),
        throwsA(isA<RenderCancelledException>()),
      );
      await until(() => engine.isReading('Two.'));
      control.cancel();
      await job;
      expect(await small.size(), 0);
      engine.release('Two.');
      await pumpEventQueue();
      await small.size();
    });

    test('xoá cache giữa chừng: bài vẫn đủ câu', () async {
      final id = await dialogue(['One.', 'Two.', 'Three.']);
      await renderOn(disk, id);
      final turns = await segments.getByProject(id);
      await segments.setContent(turns.first.id, 'New.');
      engine.hold.add('New.');
      engine.read.clear();
      final job = render(id, on: disk);
      await until(() => engine.isReading('New.'));
      await disk.clear();
      engine.release('New.');
      await job;
      await disk.size();
      expect(engine.read, ['New.', 'Two.', 'Three.']);
      expect((await result(id)).$2.sentences, hasLength(3));
    });
  });

  group('nhịp đọc của bài', () {
    late ProjectRepository projects;
    setUp(() => projects = ProjectRepository(db));

    Future<LessonTuning> tuning(int id) async =>
        LessonTuning((await projects.findById(id))!.settings, {
          for (final c in await CharacterRepository(db).getByProject(id))
            c.id: c.speedOffset,
        });
    Future<void> tune(int id, LessonTuning tuning) async {
      expect(await projects.saveTuning(id, tuning), isTrue);
      engine.read.clear();
      engine.speeds.clear();
    }

    Future<AudioStatus> status(int id) async =>
        (await projects
                .watchAll(activeModelId: VoicePack.standard.modelId)
                .first)
            .firstWhere((s) => s.project.id == id)
            .audioStatus;

    /// Các mẫu của từng câu, lấy từ WAV theo timeline; ngoài câu là im lặng.
    Future<List<Int16List>> spoken(int id) async {
      final (wav, timeline) = await result(id);
      expect(wav, hasLength(44 + timeline.sampleCount * 2));
      expect(
        ByteData.sublistView(wav).getUint32(40, Endian.little),
        timeline.sampleCount * 2,
      );
      final samples = Int16List.fromList([
        for (var i = 0; i < timeline.sampleCount; i++)
          ByteData.sublistView(wav).getInt16(44 + i * 2, Endian.little),
      ]);
      var end = 0;
      for (final s in timeline.sentences) {
        expect(samples.sublist(end, s.startSample), everyElement(0));
        end = s.endSample;
      }
      expect(samples.sublist(end), everyElement(0));
      return [
        for (final s in timeline.sentences)
          samples.sublist(s.startSample, s.endSample),
      ];
    }

    test('đổi tốc độ chung: đọc lại mọi câu bằng tham số speed của model; đổi '
        'về thì bài lại là mới', () async {
      final id = await dialogue(['One. Two.', 'Three.']);
      await render(id);
      expect(engine.speeds, [1.0, 1.0, 1.0]);
      final before = await tuning(id);
      await tune(id, before.withSettings(const LessonSettings(speed: 85)));
      expect(await status(id), AudioStatus.stale);
      await render(id);
      expect(engine.read, ['One.', 'Two.', 'Three.']);
      expect(engine.speeds, [0.85, 0.85, 0.85]);
      expect(await status(id), AudioStatus.ready);

      // Câu ở tốc độ cũ còn trong cache nên quay lại không phải đọc.
      await tune(id, before);
      expect(await status(id), AudioStatus.stale);
      await render(id);
      expect(engine.read, isEmpty);
      expect(await status(id), AudioStatus.ready);
    });

    test('đổi tốc độ một nhân vật: chỉ đọc lại câu của người đó', () async {
      final id = await dialogue(['One.', 'Two.', 'Three.', 'Four.']);
      await render(id);
      final before = await tuning(id);
      final second = before.speedOffsets.keys.last;
      await tune(id, before.withSpeed(second, 90));
      await render(id);
      expect(engine.read, ['Two.', 'Four.']);
      expect(engine.speeds, [0.9, 0.9]);
    });

    test('đổi khoảng nghỉ: 0 lời gọi model kể cả khi cache đã trống, tiếng giữ '
        'nguyên từng mẫu, timeline đúng', () async {
      final id = await dialogue(['One. Two!', '...', 'Three four. Five.']);
      engine.unknownWords['Two!'] = ['Two'];
      await render(id);
      final before = await spoken(id);
      cache.entries.clear();
      for (final settings in const [
        LessonSettings(
          sentencePauseMs: 1000,
          turnPauseMs: 2500,
          edgePauseMs: 3000,
        ),
        LessonSettings(sentencePauseMs: 0, turnPauseMs: 0),
        LessonSettings(sentencePauseMs: 0, turnPauseMs: 0, edgePauseMs: 100),
        LessonSettings(),
      ]) {
        await tune(id, LessonTuning(settings));
        expect(await status(id), AudioStatus.needsMix);
        await render(id);
        expect(engine.read, isEmpty);
        expect(await status(id), AudioStatus.ready);
        expect(await spoken(id), before);

        final timeline = (await result(id)).$2;
        final sentence = settings.sentencePauseMs * 24;
        final turn = settings.turnPauseMs * 24;
        final edge = settings.edgePauseMs * 24;
        final starts = [for (final s in timeline.sentences) s.startSample];
        // Dài 4, 4, 0, 11 và 5 mẫu. Hết lượt chỉ nghỉ giữa lượt.
        expect(starts[0], edge);
        expect(starts[1], edge + 4 + sentence);
        expect(starts[3], edge + 8 + sentence + turn);
        expect(starts[4], edge + 19 + 2 * sentence + turn);
        expect(timeline.sampleCount, 2 * edge + 24 + 2 * sentence + turn);
        expect(timeline.sentences[1].unknownWords, ['Two']);
        expect(
          (await audios.find(id))!.durationMs,
          timeline.duration.inMilliseconds,
        );
        // Bản cũ đã được dọn.
        expect(storedAudio(store), [(await audios.find(id))!.directory]);
      }
    });

    test('ghép lại giống hệt tạo mới với cùng khoảng nghỉ', () async {
      const settings = LessonSettings(
        sentencePauseMs: 700,
        turnPauseMs: 1100,
        edgePauseMs: 900,
      );
      const lines = ['One. Two.', '?!', 'Three.', 'Four. Five. Six.'];
      final mixed = await dialogue(lines);
      await render(mixed);
      await tune(mixed, LessonTuning(settings));
      await render(mixed);
      final fresh = await dialogue(lines);
      await tune(fresh, LessonTuning(settings));
      await render(fresh);
      final (wavA, timelineA) = await result(mixed);
      final (wavB, timelineB) = await result(fresh);
      expect(wavA, wavB);
      expect(
        [for (final s in timelineA.sentences) (s.startSample, s.endSample)],
        [for (final s in timelineB.sentences) (s.startSample, s.endSample)],
      );
      expect(timelineA.sampleCount, timelineB.sampleCount);
    });

    test('ghép lại thì vẫn nghe tiếp đúng chỗ; tạo lại thì từ đầu', () async {
      final id = await dialogue(['One.', 'Two.']);
      await render(id);
      Future<void> listenTo(Duration position) async => audios.savePosition(
        id,
        directory: (await audios.find(id))!.directory,
        position: position,
      );
      // Giữa khoảng nghỉ 0,8 giây.
      await listenTo(const Duration(milliseconds: 400));
      await tune(
        id,
        LessonTuning(
          const LessonSettings(turnPauseMs: 3000, edgePauseMs: 2000),
        ),
      );
      await render(id);
      final row = (await audios.find(id))!;
      // Cuối câu 1, sau 2 giây nghỉ đầu bài.
      expect(row.positionMs, 2000);
      expect((await result(id)).$2.sentenceAt(const Duration(seconds: 2)), 0);

      await tune(id, LessonTuning(const LessonSettings(speed: 85)));
      await render(id);
      expect((await audios.find(id))!.positionMs, 0);
    });

    test(
      'đổi cả tốc độ lẫn khoảng nghỉ, hoặc sửa chữ: tạo như thường',
      () async {
        final id = await dialogue(['One.', 'Two.']);
        await render(id);
        await tune(
          id,
          LessonTuning(const LessonSettings(speed: 90, turnPauseMs: 0)),
        );
        await render(id);
        expect(engine.read, ['One.', 'Two.']);
        expect(await status(id), AudioStatus.ready);

        await tune(id, LessonTuning(const LessonSettings(speed: 90)));
        final turns = await segments.getByProject(id);
        await segments.setContent(turns.first.id, 'New.');
        await render(id);
        expect(engine.read, ['New.']);
        expect(await status(id), AudioStatus.ready);
      },
    );

    test(
      'tệp của bản cũ mất hoặc bị cắt: tạo lại từ cache, vẫn đủ câu',
      () async {
        final id = await dialogue(['One.', 'Two.']);
        await render(id);
        for (final (i, breakFile) in <void Function(File)>[
          (file) => file.deleteSync(),
          (file) =>
              file.writeAsBytesSync(file.readAsBytesSync().sublist(0, 60)),
          (file) => file.parent.deleteSync(recursive: true),
        ].indexed) {
          breakFile(File(store.wavPath((await audios.find(id))!.directory)));
          await tune(
            id,
            LessonTuning(LessonSettings(turnPauseMs: 100 * (i + 1))),
          );
          await render(id);
          expect(engine.read, isEmpty);
          expect(await spoken(id), hasLength(2));
          expect(await status(id), AudioStatus.ready);
          expect(storedAudio(store), hasLength(1));
        }
      },
    );

    test('không đổi gì mà tạo lại thì vẫn qua model hoặc cache', () async {
      final id = await dialogue(['One.']);
      await render(id);
      cache.entries.clear();
      engine.read.clear();
      await render(id);
      expect(engine.read, ['One.']);
    });
  });

  group('tag', () {
    const second = 24000;

    /// (chữ trong transcript, số mẫu im lặng trước câu), sau cùng là im lặng cuối
    /// bài.
    List<(String, int)> rests(Timeline timeline) {
      var end = 0;
      final sentences = <(String, int)>[];
      for (final s in timeline.sentences) {
        sentences.add((s.text, s.startSample - end));
        end = s.endSample;
      }
      return [...sentences, ('', timeline.sampleCount - end)];
    }

    test('journey 2 và 3: đọc đúng từng chữ, transcript dễ đọc, câu đánh vần '
        'đếm là một câu', () async {
      final id = await dialogue([
        'My surname is {spell:WALLACE}. Bye.',
        'Call {digits:07700 900461} now. I {say:read|red} it.',
      ]);
      await render(id);
      expect(engine.read, [
        'My surname is', 'W.', 'A.', 'double L.', 'C.', 'E.', //
        'Bye.',
        'Call oh, seven, seven, oh, oh... nine, oh, oh, four, six, one now.',
        'I red it.',
      ]);
      final (_, timeline) = await result(id);
      expect(
        [for (final s in timeline.sentences) s.text],
        [
          'My surname is W-A-L-L-A-C-E.', 'Bye.', //
          'Call 07700 900461 now.', 'I read it.',
        ],
      );
      expect(progress.last.total, 4);
      expect(
        progress.map((p) => p.text).nonNulls,
        everyElement(isNot(contains('{'))),
      );

      // Đổi một chữ cái: chỉ câu đó, tính là một câu.
      final turn = (await segments.getByProject(id)).first;
      await segments.setContent(turn.id, 'My surname is {spell:WALTACE}. Bye.');
      engine.read.clear();
      progress.clear();
      await render(id);
      expect(engine.read, ['L.', 'T.']);
      expect(progress.last.regenerated, 1);
    });

    test(
      '[pause N] là im lặng đúng số mẫu trong WAV, thay cho nghỉ câu và nghỉ '
      'lượt; không bao giờ vào model',
      () async {
        final id = await dialogue([
          '[pause 1] One. [pause 2] Two.',
          '[pause 3]',
          'Three. Four. [pause 0.5]',
          '[pause 1.5]',
        ]);
        await render(id);
        expect(engine.read, ['One.', 'Two.', 'Three.', 'Four.']);
        final (wav, timeline) = await result(id);
        expect(rests(timeline), [
          ('One.', second),
          ('Two.', 2 * second),
          ('Three.', 3 * second),
          ('Four.', _sentencePause),
          ('', 2 * second),
        ]);
        final bytes = ByteData.sublistView(wav);
        expect(wav, hasLength(44 + timeline.sampleCount * 2));
        for (var i = 0; i < second; i++) {
          expect(bytes.getInt16(44 + i * 2, Endian.little), 0);
        }
      },
    );

    test('đổi N: không gọi model lần nào, khoảng nghỉ đổi đúng', () async {
      final id = await dialogue([
        'One [pause 2] two. [pause 1] Three.',
        'Bye.',
      ]);
      await render(id);
      final (_, before) = await result(id);
      final turn = (await segments.getByProject(id)).first;
      await segments.setContent(turn.id, 'One [pause 4] two. [pause 3] Three.');
      engine.read.clear();
      await render(id);
      expect(engine.read, isEmpty);
      expect(progress.last.regenerated, isNull);
      final (_, after) = await result(id);
      expect(after.sampleCount - before.sampleCount, 4 * second);
      expect(
        after.sentences.first.endSample - before.sentences.first.endSample,
        2 * second,
      );
    });

    test(
      'ghép lại vì đổi nghỉ câu thì khoảng nghỉ của tag giữ nguyên',
      () async {
        final id = await dialogue(['One. [pause 2] Two. Three. [pause 1]']);
        await render(id);
        cache.entries.clear();
        engine.read.clear();
        final projects = ProjectRepository(db);
        await projects.saveTuning(
          id,
          LessonTuning(const LessonSettings(sentencePauseMs: 1000)),
        );
        await render(id);
        expect(engine.read, isEmpty);
        final (_, timeline) = await result(id);
        expect(rests(timeline), [
          ('One.', 0),
          ('Two.', 2 * second),
          ('Three.', second),
          ('', second),
        ]);
      },
    );

    test('đổi tuỳ chọn: chỉ câu có tag liên quan đọc lại', () async {
      final id = await dialogue(['Room 505. {spell:ANNA}', '{digits:505}']);
      await render(id);
      expect(engine.read, contains('double N.'));
      engine.read.clear();
      await ProjectRepository(db).saveTuning(
        id,
        LessonTuning(
          const LessonSettings(tags: TagOptions(doubleLetters: false)),
        ),
      );
      await render(id);
      expect(engine.read, ['N.']);
      engine.read.clear();
      await ProjectRepository(db).saveTuning(
        id,
        LessonTuning(
          const LessonSettings(
            tags: TagOptions(doubleLetters: false, zeroAsOh: false),
          ),
        ),
      );
      await render(id);
      expect(engine.read, ['five, zero, five']);
    });

    test('tag sai: báo số lỗi, không đọc câu nào, bài cũ còn nguyên', () async {
      final id = await dialogue(['Hi.', 'Bye.']);
      await render(id);
      final old = (await audios.find(id))!.directory;
      engine.read.clear();
      final turns = await segments.getByProject(id);
      await segments.setContent(turns[0].id, 'Wait [pause 10');
      await segments.setContent(turns[1].id, '{spell:} {digits:x}');
      await expectLater(
        render(id),
        throwsA(isA<RenderTagException>().having((e) => e.count, 'count', 3)),
      );
      expect(engine.read, isEmpty);
      expect((await audios.find(id))!.directory, old);
      expect(storedAudio(store), [old]);
    });

    test('bài chỉ có [pause N] thì không có gì để đọc', () async {
      final id = await dialogue(['[pause 3]']);
      await expectLater(
        render(id),
        throwsA(isA<RenderNothingToReadException>()),
      );
    });
  });

  group('cấu trúc bài thi', () {
    const second = 24000;
    const beepSamples = second ~/ 2;
    const exam = ExamSettings(
      enabled: true,
      questionSeconds: 20,
      texts: {
        LessonPart.intro: 'Listen. Part one.',
        LessonPart.question: 'Look.',
        LessonPart.again: 'Again.',
      },
    );

    Future<void> set(int id, LessonSettings settings) async {
      await ProjectRepository(db).saveTuning(id, LessonTuning(settings));
      engine.read.clear();
    }

    Future<AudioStatus> status() async =>
        (await ProjectRepository(db)
                .watchAll(activeModelId: VoicePack.standard.modelId)
                .first)
            .single
            .audioStatus;

    /// Mọi thứ nghe được theo thứ tự, lấy từ chính WAV: chữ của câu, hoặc số mẫu
    /// im lặng.
    Future<List<Object>> heard(int id) async {
      final (wav, timeline) = await result(id);
      expect(wav, hasLength(44 + timeline.sampleCount * 2));
      final data = ByteData.sublistView(wav, 44);
      int at(int i) => data.getInt16(i * 2, Endian.little);
      final items = [
        for (final s in timeline.sentences)
          if (s.isAudible) (s.startSample, s.endSample, s.text),
        for (final s in timeline.sounds)
          if (s.part == LessonPart.beep) (s.startSample, s.endSample, 'beep'),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final order = <Object>[];
      var end = 0;
      final samples = <String, List<int>>{};
      for (final (from, to, name) in [
        ...items,
        (timeline.sampleCount, timeline.sampleCount, ''),
      ]) {
        for (var i = end; i < from; i++) {
          if (at(i) != 0) fail('có tiếng trong khoảng lặng trước "$name"');
        }
        if (from > end) order.add(from - end);
        if (name.isEmpty) break;
        final sound = [for (var i = from; i < to; i++) at(i)];
        expect(sound.any((s) => s != 0), isTrue, reason: name);
        // Lần nào cũng đúng từng mẫu của lần đầu.
        expect(sound, samples[name] ??= sound, reason: name);
        order.add(name);
        end = to;
      }
      return order;
    }

    test(
      'journey: beep, câu giới thiệu, 20 giây im lặng, bài, câu báo nghe lại, '
      'bài, beep; mỗi câu chỉ gọi model một lần',
      () async {
        final id = await dialogue(['One.', 'Two. Three!']);
        await set(id, const LessonSettings(exam: exam));
        await render(id);
        expect(await heard(id), [
          'beep', _turnPause, 'Listen.', _sentencePause, 'Part one.', //
          _turnPause, 'Look.', 20 * second,
          'One.', _turnPause, 'Two.', _sentencePause, 'Three!',
          _turnPause, 'Again.', _turnPause,
          'One.', _turnPause, 'Two.', _sentencePause, 'Three!',
          _turnPause, 'beep',
        ]);
        expect(engine.read, [
          'Listen.',
          'Part one.',
          'Look.',
          'One.',
          'Two.',
          'Three!',
          'Again.', //
        ]);
        expect(progress.last.total, 7);
        final (_, timeline) = await result(id);
        expect(
          (await audios.find(id))!.durationMs,
          timeline.duration.inMilliseconds,
        );
        expect(
          [for (final s in timeline.sounds) s.endSample - s.startSample],
          [
            beepSamples, 20 * second, beepSamples, //
          ],
        );
        expect(await status(), AudioStatus.ready);
      },
    );

    test(
      'đổi số lần phát, beep, bỏ câu dẫn, tắt cả nhóm: 0 lời gọi model kể cả '
      'khi cache trống; giống hệt tạo mới, không lặp chồng',
      () async {
        final id = await dialogue(['One.', 'Two. Three!']);
        await set(
          id,
          LessonSettings(edgePauseMs: 1000, exam: exam.copyWith(plays: 3)),
        );
        await render(id);
        for (final next in [
          exam,
          exam.copyWith(plays: 3, beep: false),
          exam.copyWith(plays: 1),
          exam.withText(LessonPart.intro, '').copyWith(questionSeconds: 0),
          const ExamSettings(),
        ]) {
          final settings = LessonSettings(edgePauseMs: 1000, exam: next);
          // Lần nào cũng từ một bản đã phát ba lần.
          await set(
            id,
            LessonSettings(edgePauseMs: 1000, exam: exam.copyWith(plays: 3)),
          );
          await render(id);
          cache.entries.clear();
          await set(id, settings);
          expect(await status(), AudioStatus.needsMix);
          await render(id);
          expect(engine.read, isEmpty, reason: settings.toJson());
          expect(await status(), AudioStatus.ready);
          final mixed = await result(id);
          // Không đổi gì mà bấm tạo lại thì đọc lại từ đầu.
          await render(id);
          expect(engine.read, isNotEmpty);
          final created = await result(id);
          expect(mixed.$2.toJson(), created.$2.toJson());
          expect(mixed.$1, created.$1);
          cache.entries.clear();
        }
      },
    );

    test('bài tạo trước khi có cấu trúc: bật lên chỉ đọc các câu dẫn, đổi thời '
        'gian đọc câu hỏi chỉ đọc câu báo số giây', () async {
      final id = await dialogue(['One.', 'Two.']);
      await render(id);
      expect(await status(), AudioStatus.ready);
      cache.entries.clear();
      // Đúng tệp của bản app trước.
      final (_, timeline) = await result(id);
      final directory = (await audios.find(id))!.directory;
      File('${store.root.path}/$directory/timeline.json').writeAsStringSync(
        jsonEncode({
          ...timeline.toJson()..remove('sounds'),
          'version': 1,
          'sentences': [
            for (final sentence in timeline.toJson()['sentences']! as List)
              {...sentence as Map}
                ..remove('part')
                ..remove('play'),
          ],
        }),
      );
      await set(id, const LessonSettings(exam: ExamSettings(enabled: true)));
      expect(await status(), AudioStatus.stale);
      await render(id);
      expect(engine.read, [
        'You will hear a conversation between two people.',
        'You now have thirty seconds to look at the questions.',
        'Now listen again.',
      ]);
      cache.entries.clear();
      await set(
        id,
        const LessonSettings(
          exam: ExamSettings(enabled: true, questionSeconds: 45),
        ),
      );
      await render(id);
      expect(engine.read, [
        'You now have forty-five seconds to look at the questions.',
      ]);
      expect(await status(), AudioStatus.ready);
      expect((await heard(id)).where((item) => item == 45 * second), [
        45 * second,
      ]);

      // Câu báo tự viết không có số giây thì chỉ ghép lại.
      final edited = const ExamSettings(
        enabled: true,
        questionSeconds: 45,
      ).withText(LessonPart.question, 'Read the questions.');
      await set(id, LessonSettings(exam: edited));
      await render(id);
      expect(engine.read, ['Read the questions.']);
      cache.entries.clear();
      await set(id, LessonSettings(exam: edited.copyWith(questionSeconds: 10)));
      await render(id);
      expect(engine.read, isEmpty);
      expect(await heard(id), contains(10 * second));
    });

    test(
      'đổi giọng người dẫn: chỉ đọc lại câu dẫn; đổi tốc độ chung thì câu dẫn '
      'theo',
      () async {
        final id = await dialogue(['One.', 'Two.']);
        await set(id, const LessonSettings(exam: exam));
        await render(id);
        await set(
          id,
          LessonSettings(exam: exam.copyWith(voiceId: 'am_michael')),
        );
        expect(await status(), AudioStatus.stale);
        await render(id);
        expect(engine.read, ['Listen.', 'Part one.', 'Look.', 'Again.']);
        engine.speeds.clear();
        await set(id, const LessonSettings(speed: 85, exam: exam));
        await render(id);
        expect(engine.speeds, everyElement(0.85));
        expect(engine.read, hasLength(6));
      },
    );

    test('[pause N] và tag trong câu dẫn; câu dẫn chỉ có dấu câu', () async {
      final id = await dialogue(['One. [pause 2]']);
      await set(
        id,
        LessonSettings(
          exam: exam
              .withText(LessonPart.intro, 'Unit {spell:AB}. [pause 3]')
              .withText(LessonPart.question, '...')
              .withText(LessonPart.again, '[pause 1] Again.'),
        ),
      );
      await render(id);
      final (_, timeline) = await result(id);
      final s = timeline.sentences;
      expect(
        [for (final x in s) x.text],
        [
          'Unit A-B.', '...', 'One.', 'Again.', 'One.', //
        ],
      );
      // Thời gian đọc câu hỏi thay cho [pause 3] đứng ngay trước nó.
      expect(s[2].startSample - s[0].endSample, 20 * second);
      expect(s[3].startSample - s[2].endSample, 3 * second);
      expect(timeline.sounds.last.startSample - s[4].endSample, 2 * second);
    });

    test('tag sai trong câu dẫn: báo số lỗi, không đọc gì', () async {
      final id = await dialogue(['One.']);
      await set(
        id,
        LessonSettings(exam: exam.withText(LessonPart.intro, 'Unit {spell:')),
      );
      await expectLater(
        render(id),
        throwsA(isA<RenderTagException>().having((e) => e.count, 'count', 1)),
      );
      expect(engine.read, isEmpty);
    });

    test(
      'câu dẫn không đọc được: báo đúng câu nào; câu của bài vẫn đếm từ 1',
      () async {
        final id = await dialogue(['One.', 'Two.']);
        await set(id, const LessonSettings(exam: exam));
        const broken = TtsFailedException('x');
        Matcher error(LessonPart part, int number, int turn) => throwsA(
          isA<RenderSentenceException>()
              .having((e) => e.part, 'part', part)
              .having((e) => (e.number, e.turn), 'number, turn', (
                number,
                turn,
              )),
        );
        engine.errors['Part one.'] = [broken, broken];
        await expectLater(render(id), error(LessonPart.intro, 2, 1));
        engine.errors['Two.'] = [broken, broken];
        await expectLater(render(id), error(LessonPart.body, 2, 2));
        expect(storedAudio(store), isEmpty);
      },
    );

    test('ghép lại thì vẫn nghe tiếp đúng lần phát, đúng chỗ', () async {
      final id = await dialogue(['One.', 'Two.']);
      await set(id, LessonSettings(exam: exam.copyWith(plays: 3)));
      await render(id);
      final (_, before) = await result(id);
      final row = (await audios.find(id))!;
      final second = before.sentences.lastWhere(
        (s) => s.text == 'Two.' && s.play == 2,
      );
      await audios.savePosition(
        id,
        directory: row.directory,
        position: second.seekPosition,
      );
      await set(id, LessonSettings(exam: exam.copyWith(beep: false)));
      await render(id);
      final (_, after) = await result(id);
      final index = after.sentenceAt(
        Duration(milliseconds: (await audios.find(id))!.positionMs + 1),
      )!;
      final now = after.sentences[index];
      expect((now.text, now.play), ('Two.', 2));
    });

    test('tệp cũ bị cắt: đọc lại từ đầu, vẫn đủ phần', () async {
      final id = await dialogue(['One.']);
      await set(id, const LessonSettings(exam: exam));
      await render(id);
      final before = await heard(id);
      File(store.wavPath((await audios.find(id))!.directory)).deleteSync();
      cache.entries.clear();
      await set(id, LessonSettings(exam: exam.copyWith(beep: false)));
      await render(id);
      expect(engine.read, hasLength(5));
      expect((await heard(id)).whereType<String>(), [
        for (final item in before)
          if (item is String && item != 'beep') item,
      ]);
    });

    test(
      'đoạn văn: câu mẫu riêng, giọng người dẫn khác giọng đọc bài',
      () async {
        final project = await segments.createPassage(
          title: 'Farm',
          accent: ProjectAccent.uk,
          text: 'One.\n\nTwo.',
        );
        await set(
          project.id,
          const LessonSettings(exam: ExamSettings(enabled: true)),
        );
        await render(project.id);
        expect(engine.read.first, 'You will hear a talk.');
        final script = (await audios.readScript(
          project.id,
          VoicePack.standard,
        ))!;
        expect(script.settings.exam.voiceId, isNotNull);
        expect(script.settings.exam.voiceId, isNot(script.lines.first.voiceId));
        expect(await status(), AudioStatus.ready);
      },
    );
  });

  group('từ điển phát âm (US-29)', () {
    ReadingRule rule(String word, String reading) =>
        (word: word, reading: reading, matchCase: false);

    test('chỉ đọc lại câu có từ đó; transcript giữ chữ gốc; từ trong cách đọc '
        'không bị báo là từ lạ', () async {
      final dictionary = PronunciationRepository(db);
      final id = await dialogue([
        'Mr. Nguyen is here. Hello.',
        'Hi {spell:Nguyen}.',
      ]);
      await render(id);
      expect(await dictionary.save(rule('nguyen', 'Zwin')), 1);
      engine.read.clear();
      engine.unknownWords['Mister Zwin is here.'] = ['Zwin', 'here'];
      await render(id);
      expect(engine.read, ['Mister Zwin is here.']);
      final (_, timeline) = await result(id);
      expect(timeline.sentences.first.text, 'Mr. Nguyen is here.');
      expect(timeline.sentences.first.unknownWords, ['here']);

      // Xoá mục thì cách đọc cũ còn trong cache.
      engine.read.clear();
      await dictionary.delete('nguyen');
      await render(id);
      expect(engine.read, isEmpty);
    });

    test('chỉ câu dẫn đổi thì nội dung bài chép từ bản cũ', () async {
      final id = await dialogue(['One.', 'Two.']);
      final project = (await ProjectRepository(db).findById(id))!;
      await ProjectRepository(db).update(
        project.copyWith(
          settingsJson: const LessonSettings(
            exam: ExamSettings(
              enabled: true,
              texts: {LessonPart.intro: 'This is IELTS.'},
            ),
          ).toJson(),
        ),
      );
      await render(id);
      await PronunciationRepository(db).save(rule('IELTS', 'eye-elts'));
      engine.read.clear();
      cache.entries.clear();
      await render(id);
      expect(engine.read, ['This is eye-elts.']);
      final (_, timeline) = await result(id);
      expect(timeline.sentences.first.text, 'This is IELTS.');
    });
  });
}
