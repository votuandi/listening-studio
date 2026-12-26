import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/wav.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/repositories/audio_cache_repository.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/test_database.dart';

const _kokoro = 'kokoro-82m-int8';

void main() {
  late AppDatabase db;
  late AudioCacheRepository entries;
  late AudioCacheStore store;

  setUp(() {
    final root = Directory.systemTemp.createTempSync('ls_cache_');
    addTearDown(() => root.deleteSync(recursive: true));
    db = openTestDatabase();
    addTearDown(db.close);
    entries = AudioCacheRepository(db);
    store = AudioCacheStore(Directory('${root.path}/cache'), entries);
  });

  File file(String hash) => File('${store.directory.path}/$hash.wav');
  Future<void> write(String hash, [PcmAudio? audio]) =>
      store.write(hash, audio ?? fakeAudio('x' * 480), modelId: _kokoro);

  test('khoá đổi khi bất kỳ thành phần nào đổi, và chỉ khi đó', () {
    String key({
      String text = 'Hello.',
      String voice = 'bf_emma',
      double speed = 1,
      String model = _kokoro,
      String version = '1',
    }) => audioCacheKey(
      spokenText: text,
      voiceId: voice,
      speed: speed,
      modelId: model,
      modelVersion: version,
    );
    final keys = [
      key(),
      key(text: 'Hello!'),
      key(voice: 'bm_george'),
      key(speed: 0.95),
      key(model: 'kitten-nano-int8'),
      key(version: '2'),
      // Chữ dời từ phần này sang phần bên cạnh.
      key(text: 'Hello.bf_', voice: 'emma'),
      key(text: 'Hello."', voice: ',"bf_emma'),
    ];
    expect(keys.toSet(), hasLength(keys.length));
    expect(keys, everyElement(matches(RegExp(r'^[0-9a-f]{40}$'))));
    expect(key(), key());
  });

  test('ghi rồi đọc lại đủ mẫu và từ lạ; câu khác thì chưa có', () async {
    final samples = Float32List.fromList([
      for (var i = 0; i < 4800; i++) i.isEven ? 0.5 : -0.25,
    ]);
    await write('a', PcmAudio(samples, unknownWords: const ['Zorblax', '你']));
    final audio = (await store.read('a'))!;
    expect(audio.samples, hasLength(4800));
    for (final (i, sample) in audio.samples.indexed) {
      expect(sample, closeTo(samples[i], 1 / 32767));
    }
    expect(audio.unknownWords, ['Zorblax', '你']);
    expect(await store.read('b'), isNull);
    // Thư mục của app đổi được, nên bảng tra không ghi đường dẫn đầy đủ.
    expect((await entries.find('a'))!.filePath, 'a.wav');
    expect(store.directory.listSync(), hasLength(1));
  });

  test(
    'tệp mất, cắt cụt hoặc hỏng thì coi như chưa có, ghi lại được',
    () async {
      for (final damage in <void Function(File)>[
        (file) => file.deleteSync(),
        (file) => file.writeAsBytesSync(file.readAsBytesSync().sublist(0, 500)),
        (file) => file.writeAsBytesSync(const []),
        (file) => file.writeAsBytesSync(Uint8List(file.lengthSync())),
        (_) => store.directory.deleteSync(recursive: true),
      ]) {
        await write('a');
        expect(await store.read('a'), isNotNull);
        damage(file('a'));
        expect(await store.read('a'), isNull);
        expect(await entries.find('a'), isNull);
      }
      await write('a');
      expect(await store.read('a'), isNotNull);
    },
  );

  test('ghi dở dang không được coi là có', () async {
    // Dừng khi đang ghi tệp tạm.
    store.directory.createSync(recursive: true);
    File('${store.directory.path}/a.wav.1.tmp').writeAsBytesSync([1, 2, 3]);
    expect(await store.read('a'), isNull);

    // Dừng sau khi đổi tên tệp, trước khi thêm vào bảng tra.
    await write('b');
    await entries.delete(['b']);
    expect(file('b').existsSync(), isTrue);
    expect(await store.read('b'), isNull);

    // Không ghi được tệp thì không có dòng nào trong bảng tra.
    store.directory.deleteSync(recursive: true);
    File(store.directory.path).writeAsStringSync('');
    await expectLater(write('c'), throwsA(isA<FileSystemException>()));
    expect(await entries.find('c'), isNull);
  });

  test('ghi hỏng thì không để lại tệp tạm chiếm chỗ', () async {
    // Không đổi tên được đè lên một thư mục.
    Directory(file('a').path).createSync(recursive: true);
    await expectLater(write('a'), throwsA(isA<FileSystemException>()));
    expect(store.directory.listSync().whereType<File>(), isEmpty);
  });

  test('dung lượng đo từ đĩa; xoá thì mất cả tệp và bảng tra', () async {
    expect(await store.size(), 0);
    await store.clear();

    // Tệp không có trong bảng tra vẫn chiếm chỗ nên vẫn được tính và xoá.
    await write('a', fakeAudio('x' * 578));
    final orphan = File('${store.directory.path}/sub/orphan.wav');
    await orphan.create(recursive: true);
    await orphan.writeAsBytes(List.filled(300, 1));
    expect(await store.size(), 1500);

    await store.clear();
    expect(await store.size(), 0);
    expect(store.directory.existsSync(), isFalse);
    expect(await entries.getAll(), isEmpty);
  });

  group('giới hạn dung lượng', () {
    /// Mỗi câu 1000 byte: 44 byte header và 478 mẫu 16-bit.
    final sentence = fakeAudio('x' * 478);

    Set<String> files() => {
      if (store.directory.existsSync())
        for (final file in store.directory.listSync())
          file.uri.pathSegments.last,
    };
    Future<Set<String>> rows() async => {
      for (final entry in await entries.getAll()) entry.hash,
    };

    /// Ghi các câu chưa vượt giới hạn, câu đầu được dùng lâu nhất.
    Future<void> fill(List<String> hashes) async {
      for (final (i, hash) in hashes.indexed) {
        await write(hash, sentence);
        file(hash).setLastModifiedSync(DateTime(2020, 1, 1 + i));
      }
    }

    /// Dọn xong thì còn tối đa [left] byte, tức 90% của giới hạn.
    AudioCacheStore limited(int left) => store = AudioCacheStore(
      store.directory,
      entries,
      limit: (left / 0.9).ceil(),
    );

    test('mặc định 500 MB', () {
      expect(store.limit, 500 * 1000 * 1000);
    });

    test('vượt thì xoá câu dùng lâu nhất, đủ để về dưới giới hạn', () async {
      limited(3000);
      await fill(['a', 'b', 'c']);
      expect(files(), {'a.wav', 'b.wav', 'c.wav'});
      await write('d', sentence);
      expect(files(), {'b.wav', 'c.wav', 'd.wav'});
      expect(await rows(), {'b', 'c', 'd'});
      expect(await store.size(), 3000);

      // Một câu dài đẩy nhiều câu cũ ra.
      await write('e', fakeAudio('x' * 978));
      expect(files(), {'d.wav', 'e.wav'});
      expect(await store.read('b'), isNull);
      expect(await store.read('d'), isNotNull);
    });

    test('cache đầy: dọn dư ra 10% nên không quét lại sau mỗi câu', () async {
      final counted = _CountedList(db);
      store = AudioCacheStore(store.directory, counted, limit: 20000);
      for (var i = 0; i < 40; i++) {
        await write('$i', sentence);
        expect(files().length, lessThanOrEqualTo(20));
      }
      // Lần đầu để đo, rồi cứ ba câu một lần từ câu thứ 21.
      expect(counted.scans, 8);
      expect(files(), hasLength(greaterThanOrEqualTo(18)));
      expect({for (final hash in await rows()) '$hash.wav'}, files());
    });

    test('đọc lại một câu là vừa dùng nó', () async {
      limited(3000);
      await fill(['a', 'b', 'c']);
      expect(await store.read('a'), isNotNull);
      await write('d', sentence);
      expect(files(), {'a.wav', 'c.wav', 'd.wav'});
    });

    test('không xoá câu đang giữ, dù vượt giới hạn; thả ra thì dọn', () async {
      limited(2000);
      await fill(['a', 'b']);
      final releaseJob = await store.hold(['a', 'b', 'c', 'd']);
      final releasePreview = await store.hold(['a']);
      await write('c', sentence);
      await write('d', sentence);
      expect(files(), hasLength(4));

      releaseJob();
      await store.trim();
      expect(files(), {'a.wav', 'd.wav'});
      // Thả hai lần không làm mất phần nơi khác đang giữ.
      releaseJob();
      await write('e', sentence);
      expect(files(), {'a.wav', 'e.wav'});

      releasePreview();
      await write('f', sentence);
      expect(files(), {'e.wav', 'f.wav'});
    });

    test('thả câu thì tự dọn, không đợi lần ghi sau', () async {
      limited(1000);
      final release = await store.hold(['a', 'b']);
      await fill(['a', 'b']);
      release();
      // `size` xếp sau lượt dọn.
      expect(await store.size(), 1000);
      expect(files(), {'b.wav'});
    });

    test('dọn tệp tạm và tệp không có trong bảng tra, bỏ dòng mất tệp; câu '
        'còn tốt giữ nguyên', () async {
      await fill(['a', 'b']);
      file('b').deleteSync();
      File('${store.directory.path}/c.wav.7.tmp').writeAsBytesSync([1, 2]);
      file('orphan').writeAsBytesSync([1, 2, 3]);
      await store.trim();
      expect(files(), {'a.wav'});
      expect(await rows(), {'a'});
      expect(await store.size(), 1000);
    });

    test('dọn trong lúc đang ghi: không đụng câu nào đang ghi', () async {
      final work = [
        for (var i = 0; i < 20; i++) ...[write('$i', sentence), store.trim()],
      ];
      await Future.wait(work);
      expect(await rows(), {for (var i = 0; i < 20; i++) '$i'});
      expect(files(), {for (var i = 0; i < 20; i++) '$i.wav'});
    });

    test('ghi, dọn, xoá hết cùng lúc: tệp và bảng tra vẫn khớp', () async {
      limited(3000);
      await Future.wait([
        for (var i = 0; i < 12; i++) ...[
          write('$i', sentence),
          if (i == 5) store.clear(),
          if (i.isEven) store.read('${i ~/ 2}'),
        ],
      ]);
      expect({for (final hash in await rows()) '$hash.wav'}, files());
      expect(files(), {'9.wav', '10.wav', '11.wav'});
      expect(await store.size(), 3000);
    });

    test(
      'hệ điều hành xoá cả thư mục: vẫn ghi tiếp được, số đo đúng',
      () async {
        limited(2000);
        await fill(['a', 'b']);
        store.directory.deleteSync(recursive: true);
        expect(await store.known(['a', 'b']), isEmpty);
        expect(await store.size(), 0);
        await write('c', sentence);
        expect(files(), {'c.wav'});
        expect(await rows(), {'c'});
        expect(await store.size(), 1000);
      },
    );

    test('câu mất tệp không được báo là đã có', () async {
      await fill(['a', 'b']);
      file('a').deleteSync();
      expect(await store.known(['a', 'b', 'c']), {'b'});
    });

    test('câu có tệp hỏng không được báo là đã có', () async {
      await fill(['cut', 'empty', 'header', 'other', 'good']);
      final bytes = file('cut').readAsBytesSync();
      file('cut').writeAsBytesSync(bytes.sublist(0, 500));
      file('empty').writeAsBytesSync([]);
      file('header').writeAsBytesSync([0, ...bytes.skip(1)]);
      // Trọn vẹn nhưng dài khác với bảng tra.
      file('other').writeAsBytesSync(encodeWav16(Float32List(240), 24000));
      expect(await store.known(['cut', 'empty', 'header', 'other', 'good']), {
        'good',
      });
    });

    test('dọn hỏng thì câu vừa ghi vẫn dùng được', () async {
      limited(1000);
      await fill(['a']);
      store = AudioCacheStore(store.directory, _NoList(entries), limit: 1000);
      await write('b', sentence);
      expect(await store.read('b'), isNotNull);
    });
  });
}

/// Đọc cả bảng tra thì hỏng, còn lại như thật.
class _NoList extends Fake implements AudioCacheRepository {
  _NoList(this._real);

  final AudioCacheRepository _real;

  @override
  Future<List<AudioCacheEntry>> getAll() => throw Exception('hỏng');

  @override
  Future<AudioCacheEntry?> find(String hash) => _real.find(hash);

  @override
  Future<AudioCacheEntry> save({
    required String hash,
    required String filePath,
    required int durationMs,
    required String modelId,
    List<String> unknownWords = const [],
  }) => _real.save(
    hash: hash,
    filePath: filePath,
    durationMs: durationMs,
    modelId: modelId,
    unknownWords: unknownWords,
  );
}

/// Đếm số lần đọc cả bảng tra, tức số lần quét cache.
class _CountedList extends AudioCacheRepository {
  _CountedList(super._db);

  int scans = 0;

  @override
  Future<List<AudioCacheEntry>> getAll() {
    scans++;
    return super.getAll();
  }
}
