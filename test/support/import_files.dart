import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';

/// Tệp tạm có thật, như bản sao mà trình chọn tệp trả về.
ImportFile writeImportFile(String content, {String name = 'unit5.txt'}) {
  final directory = Directory.systemTemp.createTempSync('import');
  addTearDown(() => directory.deleteSync(recursive: true));
  final file = File('${directory.path}/$name')
    ..writeAsBytesSync(utf8.encode(content));
  return ImportFile(path: file.path, name: name);
}

/// Đợi [finder]. Tệp được đọc trong isolate thật nên đồng hồ giả không đủ.
Future<void> waitForImport(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(finder, findsOneWidget);
}
