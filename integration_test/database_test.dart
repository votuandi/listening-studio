import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/database.dart';

Future<void> _openDatabaseScreen(WidgetTester tester) async {
  await openApp(tester, openConnection: openDatabaseFile);
  await tester.tap(find.text('Cài đặt'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Xem database'));
  await tester.tap(find.text('Xem database'));
  await _waitFor(tester, find.widgetWithText(ListTile, 'projects'));
}

/// DB chạy ở isolate khác nên `pumpAndSettle` có thể dừng trước khi có dữ liệu.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Finder _count(String table, int rows) => find.descendant(
  of: find.widgetWithText(ListTile, table),
  matching: find.text('$rows bản ghi'),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('seed ở /dev/db, khởi động lại app thì dữ liệu còn', (
    tester,
  ) async {
    await useDatabaseFile();

    await _openDatabaseScreen(tester);
    expect(_count('projects', 0), findsOneWidget);
    await tester.tap(find.text('Seed dữ liệu mẫu'));
    await _waitFor(tester, _count('projects', 2));
    expect(_count('segments', 6), findsOneWidget);

    await closeAppDatabase(tester);

    await _openDatabaseScreen(tester);
    expect(_count('projects', 2), findsOneWidget);
    expect(_count('characters', 2), findsOneWidget);
    expect(_count('segments', 6), findsOneWidget);
  });
}
