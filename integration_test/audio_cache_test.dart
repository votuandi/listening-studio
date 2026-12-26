import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/providers.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Giới hạn dung lượng và thứ tự dọn trên hệ tệp thật của máy, không cần model.
void main() {
  initIntegrationTest();

  testWidgets('cache của máy: dọn phần dở dang, câu vừa nghe được giữ, màn Gói '
      'giọng đọc hiện đúng dung lượng', (tester) async {
    await openApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    final real = await container.read(audioCacheStoreProvider.future);
    await real.clear();
    addTearDown(() {
      if (real.directory.existsSync()) {
        real.directory.deleteSync(recursive: true);
      }
    });
    final store = AudioCacheStore(
      real.directory,
      container.read(audioCacheRepositoryProvider),
      // Dọn xuống 90%, vừa đủ ba câu.
      limit: 3300 * 1000,
    );
    File file(String name) => File('${store.directory.path}/$name');
    // 20 giây ở 24 kHz, 960 KB.
    Future<void> write(String hash) => store.write(
      hash,
      PcmAudio(Float32List(20 * PcmAudio.sampleRate)),
      modelId: 'kokoro-82m-int8',
    );

    for (final (i, hash) in ['a', 'b', 'c'].indexed) {
      await write(hash);
      file('$hash.wav').setLastModifiedSync(DateTime(2020, 1, 1 + i));
    }
    file('d.wav.1.tmp').writeAsBytesSync(Uint8List(1000));
    file('orphan.wav').writeAsBytesSync(Uint8List(1000));
    expect(await store.read('a'), isNotNull);
    await write('d');
    expect(
      {for (final f in store.directory.listSync()) f.uri.pathSegments.last},
      {'a.wav', 'c.wav', 'd.wav'},
    );
    expect(await store.read('b'), isNull);

    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gói giọng đọc'));
    await tester.tap(find.text('Gói giọng đọc'));
    // 2,88 MB, làm tròn lên.
    await waitFor(tester, find.text('Cache audio 3 MB'));
    await closeApp(tester);
  });
}
