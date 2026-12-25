import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/data/repositories/audio_cache_repository.dart';

import '../../support/test_database.dart';

void main() {
  test('dung lượng đo từ đĩa; xoá thì mất cả tệp và bảng tra', () async {
    final root = Directory.systemTemp.createTempSync('ls_cache_');
    addTearDown(() => root.deleteSync(recursive: true));
    final db = openTestDatabase();
    addTearDown(db.close);
    final entries = AudioCacheRepository(db);
    final store = AudioCacheStore(Directory('${root.path}/cache'), entries);

    expect(await store.size(), 0);
    await store.clear();

    // Tệp không có trong bảng tra vẫn chiếm chỗ nên vẫn được tính và xoá.
    for (final (name, size) in [('a.wav', 1200), ('sub/orphan.wav', 300)]) {
      final file = File('${store.directory.path}/$name');
      await file.create(recursive: true);
      await file.writeAsBytes(List.filled(size, 1));
    }
    await entries.save(
      hash: 'a',
      filePath: '${store.directory.path}/a.wav',
      durationMs: 10,
      modelId: 'kokoro-82m-int8',
    );
    expect(await store.size(), 1500);

    await store.clear();
    expect(await store.size(), 0);
    expect(store.directory.existsSync(), isFalse);
    expect(await entries.getAll(), isEmpty);
  });
}
