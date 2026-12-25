import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:path_provider/path_provider.dart';

/// Tệp riêng để không đụng dữ liệu của bản dev đang cài.
const _name = 'integration_test';

QueryExecutor openDatabaseFile() => openDatabaseConnection(name: _name);

/// Bắt đầu với tệp DB trống, xoá tệp khi test xong. Test được mở app nhiều lần
/// trên cùng tệp.
Future<void> useDatabaseFile() async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  addTearDown(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false);
  await _delete();
  addTearDown(_delete);
}

/// Đóng DB của app đang mở, trước khi mở lại app trên cùng tệp.
Future<void> closeAppDatabase(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(App)))
        .read(appDatabaseProvider)
        .close();

Future<void> _delete() async {
  final directory = await getApplicationSupportDirectory();
  for (final file in directory.listSync().whereType<File>()) {
    if (file.uri.pathSegments.last.startsWith('$_name.sqlite')) {
      file.deleteSync();
    }
  }
}
