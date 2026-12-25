import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:material_ui/material_ui.dart';

/// Mở app cho một integration test với DB trong bộ nhớ, hoặc với
/// [openConnection]. Gọi lần nữa là khởi động lại app: trạng thái cũ bị bỏ và
/// DB cũ đã đóng.
Future<void> openApp(
  WidgetTester tester, {
  QueryExecutor Function() openConnection = NativeDatabase.memory,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final db = AppDatabase(openConnection());
  addTearDown(db.close);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}
