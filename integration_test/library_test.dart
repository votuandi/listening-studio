import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/features/library/project_card.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tạo hai bài, tìm, lọc, khởi động lại app thì bài còn', (
    tester,
  ) async {
    await useDatabaseFile();

    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder option(String label) => find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(label),
    );

    await openApp(tester, openConnection: openDatabaseFile);
    await tap(find.text('Tạo bài nghe đầu tiên'));
    await tap(option('Đoạn văn'));
    await waitFor(tester, find.text('Soạn đoạn văn'));
    final title = tester
        .widget<EditableText>(find.byType(EditableText))
        .controller;
    expect(title.text, matches(r'^Bài nghe \d\d/\d\d – 1$'));
    expect(title.selection.textInside(title.text), title.text);
    await tester.enterText(find.byType(EditableText), 'Unit 5 – Chợ sáng');
    await tap(find.byType(BackButton));
    await waitFor(tester, find.text('Unit 5 – Chợ sáng'));
    expect(find.text('Chưa tạo audio'), findsOneWidget);

    await tap(find.byType(FloatingActionButton));
    await tap(option('Hội thoại'));
    await waitFor(tester, find.text('Soạn hội thoại'));
    await tap(find.byType(BackButton));
    await waitFor(tester, find.text('2 bài nghe'));

    await closeAppDatabase(tester);
    await openApp(tester, openConnection: openDatabaseFile);
    await waitFor(tester, find.text('2 bài nghe'));

    await tester.enterText(find.byType(SearchBar), 'unit 5');
    await waitFor(tester, find.text('1 bài nghe'));
    expect(find.text('Unit 5 – Chợ sáng'), findsOneWidget);
    await tap(find.byTooltip('Xoá từ khoá'));
    await tap(find.widgetWithText(FilterChip, 'Hội thoại'));
    await waitFor(tester, find.text('1 bài nghe'));
    expect(find.text('Unit 5 – Chợ sáng'), findsNothing);
  });

  testWidgets('200 bài cuộn tới cuối, chỉ dựng thẻ đang thấy', (tester) async {
    await openApp(tester);
    final db = ProviderScope.containerOf(tester.element(find.byType(App)))
        .read(appDatabaseProvider);
    await db.batch(
      (batch) => batch.insertAll(db.projects, [
        for (var i = 1; i <= 200; i++)
          ProjectsCompanion.insert(
            id: Value(i),
            title: 'Bài $i',
            type: ProjectType.values[i % 2],
            accent: Accent.us,
            createdAt: DateTime(2025),
            updatedAt: DateTime(2025),
          ),
      ]),
    );
    await waitFor(tester, find.text('200 bài nghe'));

    final list = find.byType(CustomScrollView);
    for (var i = 0; i < 60 && find.text('Bài 1').evaluate().isEmpty; i++) {
      await tester.fling(list, const Offset(0, -500), 6000);
      await tester.pumpAndSettle();
      expect(find.byType(ProjectCard).evaluate().length, lessThan(20));
    }
    expect(find.text('Bài 1'), findsOneWidget);
  });
}
