import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/tts/sherpa_backend.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_config.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:text_prep/text_prep.dart';

import '../../support/model_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dictionary = gzip.decode(
    File('assets/g2p/cmudict.dict.gz').readAsBytesSync(),
  );
  final g2p = G2p.parse(utf8.decode(dictionary));
  final emma = findTtsVoice('bf_emma')!;
  final heart = findTtsVoice('af_heart')!;
  final kitten = findTtsVoice('expr-voice-2-f')!;
  String say(String text, TtsVoice voice) =>
      phonemesFor(g2p, text, voice).parts.map(String.fromCharCodes).join('|');

  test('từ điển đóng gói đúng bản CMUdict đã duyệt license', () {
    // Cùng SHA256 với spikes/tts_benchmark/tool/fetch_g2p.py.
    expect(
      '${sha256.convert(dictionary)}',
      '81917843c7f44ce2b094ac63873c2c7a4cf802040792c455ba3ca406891c3d22',
    );
    expect(File('assets/g2p/cmudict-LICENSE.txt').existsSync(), isTrue);
  });

  test('âm vị theo giọng vùng và theo model', () {
    const text = 'Hello, my name is Anna.';
    expect(say(text, emma), 'həlˈQ, mˈI nˈAm ɪz ˈanə.');
    expect(say(text, heart), 'həlˈO, mˈI nˈAm ɪz ˈænə.');
    expect(say(text, kitten), 'həlˈoʊ, mˈaɪ nˈeɪm ɪz ˈænə.');
  });

  test('câu có từ lạ vẫn đọc được và báo đúng từ lạ', () {
    final spoken = phonemesFor(g2p, 'Hello, Zorblax.', emma);
    expect(spoken.unknownWords, ['Zorblax']);
    expect(String.fromCharCodes(spoken.parts.single).split(' '), hasLength(2));
    expect(phonemesFor(g2p, 'Hello, Tuan.', emma).unknownWords, isEmpty);
  });

  test('cả câu không đọc được thì báo lỗi, không đưa câu rỗng vào model', () {
    expect(
      () => say('你好。', emma),
      throwsA(
        isA<TtsUnreadableWordsException>().having((e) => e.words, 'words', [
          '你好',
        ]),
      ),
    );
  });

  test('câu dài được cắt dưới giới hạn của model, không mất từ', () {
    // Câu dài nhất của bài mà đọc ra nhiều âm vị nhất: toàn chữ W.
    for (final text in [
      List.filled(100, 'water').join(' '),
      explain(List.filled(200, 'W').join(' ')),
      explain(List.filled(40, r'$999,999').join(' ')),
    ]) {
      for (final voice in [emma, heart, kitten]) {
        final (:parts, :unknownWords) = phonemesFor(g2p, text, voice);
        expect(unknownWords, isEmpty);
        expect(parts.length, greaterThan(1));
        for (final part in parts) {
          expect(part.length, inInclusiveRange(1, ttsMaxPhonemes));
        }
        final whole = [for (final part in parts) String.fromCharCodes(part)];
        expect(
          whole.join(' ').split(' ').length,
          text.split(RegExp('[ -]')).length,
        );
      }
    }
    expect(ttsMaxPhonemes, lessThan(505), reason: 'Kitten dừng app từ đây');
  });

  test('mã giọng không trùng, mỗi model không trùng vị trí', () {
    expect(ttsVoices.map((v) => v.id).toSet(), hasLength(ttsVoices.length));
    expect(
      ttsVoices.map((v) => (v.pack, v.speaker)).toSet(),
      hasLength(ttsVoices.length),
    );
  });

  group('chọn gói đã cài', () {
    late ModelStore store;
    late ResolveTtsBackend resolve;

    setUp(() async {
      final root = Directory.systemTemp.createTempSync('ls_tts_');
      addTearDown(() => root.deleteSync(recursive: true));
      store = ModelStore(root, _Storage());
      resolve = installedPackBackends(() async => store);
    });

    Future<void> install(String version) async {
      final bytes = packModel({
        'model.onnx': [1],
      });
      final package = modelPackage(bytes, version: version);
      final archive = store.archive(package);
      await archive.create(recursive: true);
      await archive.writeAsBytes(bytes);
      await store.install(package);
    }

    test('chưa cài hoặc không có giọng: báo lỗi rõ', () async {
      await expectLater(
        resolve('bf_emma'),
        throwsA(isA<TtsVoiceUnavailableException>()),
      );
      await install('1');
      await resolve('bf_emma');
      for (final voice in ['khong-co', kitten.id]) {
        await expectLater(
          resolve(voice),
          throwsA(isA<TtsVoiceUnavailableException>()),
          reason: voice,
        );
      }
    });

    test('cùng gói thì dùng chung model, bản mới thì nạp lại', () async {
      await install('1');
      final emmaKey = (await resolve('bf_emma')).key;
      expect((await resolve('af_heart')).key, emmaKey);
      await install('2');
      expect((await resolve('bf_emma')).key, isNot(emmaKey));
    });

    test('model hỏng: engine báo lỗi thay vì sập', () async {
      await install('1');
      final engine = TtsEngine(
        (_) async => SherpaBackendSpec(
          pack: VoicePack.standard,
          modelDir: '${store.root.path}/khong-co',
          dictionary: File('assets/g2p/cmudict.dict.gz').readAsBytesSync(),
          threads: 1,
        ),
      );
      addTearDown(engine.close);
      await expectLater(
        engine.synthesize('Hello.', voiceId: 'bf_emma'),
        throwsA(isA<TtsFailedException>()),
      );
    });
  });
}

class _Storage implements DeviceStorage {
  @override
  Future<void> excludeFromBackup(String path) async {}

  @override
  Future<int?> freeBytes(String path) async => null;
}
