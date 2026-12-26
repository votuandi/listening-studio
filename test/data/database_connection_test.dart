import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/dev_database.dart';

/// Kiểm đúng kết nối app dùng khi chạy thật, trên tệp trong thư mục tạm.
void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('ls_database_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(channel, (call) async => directory.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      directory.deleteSync(recursive: true);
    });
  });

  test('đóng rồi mở lại thì dữ liệu còn', () async {
    final first = AppDatabase(openDatabaseConnection());
    await DevDatabase(first).seedSampleData();
    final before = await first.select(first.segments).get();
    await first.close();
    expect(before, isNotEmpty);
    expect(
      File('${directory.path}/listening_studio.sqlite').existsSync(),
      isTrue,
    );

    final second = AppDatabase(openDatabaseConnection());
    addTearDown(second.close);
    expect(await second.select(second.segments).get(), before);
  });

  test('ghi lâu không chặn main isolate', () async {
    final db = AppDatabase(openDatabaseConnection());
    addTearDown(db.close);
    await db.customSelect('SELECT 1').get();

    // Nếu SQLite chạy trên isolate này thì timer không chạy được lần nào
    // trong lúc ghi.
    var ticks = 0;
    final timer = Timer.periodic(
      const Duration(milliseconds: 1),
      (_) => ticks++,
    );
    final watch = Stopwatch()..start();
    await db.customStatement(
      'WITH RECURSIVE n(i) AS '
      '(SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 300000) '
      'INSERT INTO pronunciations (word, replacement) '
      "SELECT 'word' || i, 'x' FROM n",
    );
    timer.cancel();

    expect(watch.elapsedMilliseconds, greaterThan(50));
    expect(ticks, greaterThan(10));
    expect(
      (await DevDatabase(db).watchRowCounts().first)['pronunciations'],
      300000,
    );
  });
}
