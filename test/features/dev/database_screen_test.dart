import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

Future<void> openDatabaseScreen(WidgetTester tester) async {
  await tester.tap(find.text('Cài đặt'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Xem database'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Xem database'));
  await settle(tester);
}

/// Số bản ghi đang hiện, theo tên bảng.
Map<String, String> shownCounts(WidgetTester tester) => {
  for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
    (tile.title! as Text).data!: (tile.trailing! as Text).data!,
};

void main() {
  testWidgets('bản dev: hiện số bản ghi, seed thêm 1 đoạn văn và 1 hội thoại', (
    tester,
  ) async {
    setScreen(tester, const Size(390, 1200));
    final db = openTestDatabase();
    addTearDown(db.close);
    await pumpApp(
      tester,
      flavor: Flavor.dev,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await openDatabaseScreen(tester);

    expect(shownCounts(tester), {
      for (final table in [
        'projects',
        'characters',
        'segments',
        'audio_cache',
        'exports',
        'pronunciations',
        'favorite_voices',
        'turn_drafts',
        'project_audios',
        'app_settings',
      ])
        table: '0 bản ghi',
    });

    await tester.tap(find.text('Seed dữ liệu mẫu'));
    await settle(tester);

    expect(find.text('Đã thêm 1 đoạn văn và 1 hội thoại'), findsOneWidget);
    final counts = shownCounts(tester);
    expect(counts['projects'], '2 bản ghi');
    expect(counts['characters'], '2 bản ghi');
    expect(counts['segments'], '6 bản ghi');
    expect(counts['exports'], '0 bản ghi');

    final projects = await runDb(tester, () => db.select(db.projects).get());
    expect(projects.map((p) => p.type), [
      ProjectType.passage,
      ProjectType.dialogue,
    ]);
    final segments = await runDb(tester, () => db.select(db.segments).get());
    for (final segment in segments) {
      expect(
        segment.characterId == null,
        segment.projectId == projects.first.id,
        reason: segment.content,
      );
    }
  });

  testWidgets('đọc DB lỗi thì báo và thử lại được', (tester) async {
    var broken = true;
    await pumpApp(
      tester,
      flavor: Flavor.dev,
      databaseOverrides: [
        appDatabaseProvider.overrideWith((ref) {
          final db = broken
              ? openTestDatabase(
                  NativeDatabase.memory(
                    setup: (_) => throw Exception('không mở được tệp'),
                  ),
                )
              : openTestDatabase();
          ref.onDispose(db.close);
          return db;
        }),
      ],
    );
    await openDatabaseScreen(tester);
    expect(find.text('Không đọc được database'), findsOneWidget);

    broken = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(shownCounts(tester)['projects'], '0 bản ghi');
  });

  testWidgets('seed lỗi thì báo, nút bấm lại được và không ghi dở', (
    tester,
  ) async {
    setScreen(tester, const Size(390, 1200));
    final db = openTestDatabase();
    addTearDown(db.close);
    await runDb(
      tester,
      () => db.customStatement(
        'CREATE TRIGGER block BEFORE INSERT ON characters '
        "BEGIN SELECT RAISE(ABORT, 'blocked'); END",
      ),
    );
    await pumpApp(
      tester,
      flavor: Flavor.dev,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await openDatabaseScreen(tester);
    await tester.tap(find.text('Seed dữ liệu mẫu'));
    await settle(tester);

    expect(find.text('Không thêm được dữ liệu mẫu'), findsOneWidget);
    expect(shownCounts(tester)['projects'], '0 bản ghi');
    expect(
      tester.widget<AppButton>(find.byType(AppButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('bản prod: không có trang, không có lối vào', (tester) async {
    await pumpApp(tester);
    GoRouter.of(tester.element(find.byType(NavigationBar))).go('/dev/db');
    await tester.pumpAndSettle();
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Xem database'), findsNothing);
  });

  testWidgets('màn 320 dp, chữ gấp đôi: không tràn', (tester) async {
    setScreen(tester, const Size(320, 640), textScale: 2);
    await pumpApp(tester, flavor: Flavor.dev);
    await openDatabaseScreen(tester);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });
}
