import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';

/// Tệp tạm có thật, như bản sao mà trình chọn tệp trả về.
ImportFile writeImportFile(String content, {String name = 'unit5.txt'}) =>
    writeImportBytes(utf8.encode(content), name: name);

/// Bản sao tạm của tệp mẫu trong `test/fixtures/import/`.
ImportFile copyImportFixture(String name) => writeImportBytes(
  File('test/fixtures/import/$name').readAsBytesSync(),
  name: name,
);

ImportFile writeImportBytes(List<int> bytes, {required String name}) {
  final directory = Directory.systemTemp.createTempSync('import');
  addTearDown(() => directory.deleteSync(recursive: true));
  final file = File('${directory.path}/$name')..writeAsBytesSync(bytes);
  return ImportFile(path: file.path, name: name);
}

/// Chạy [action] và trả về các dòng log nó ghi. Test phải trả lại [debugPrint]
/// trước khi kết thúc nên không dùng `addTearDown`.
Future<List<String>> captureLog(Future<void> Function() action) async {
  final lines = <String>[];
  final original = debugPrint;
  debugPrint = (message, {wrapWidth}) => lines.add('$message');
  try {
    await action();
  } finally {
    debugPrint = original;
  }
  return lines;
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
