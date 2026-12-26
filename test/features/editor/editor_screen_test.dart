import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<void> openAt(WidgetTester tester, String location) async {
    await pumpApp(
      tester,
      databaseOverrides: [
        appDatabaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
      ],
    );
    GoRouter.of(tester.element(find.byType(NavigationBar))).go(location);
    await settle(tester);
  }

  testWidgets('bài đã xoá thì báo không còn', (tester) async {
    await openAt(tester, AppRoutes.editor(99));
    expect(find.text('Bài nghe không còn'), findsOneWidget);
  });

  testWidgets('id hỏng thì về Thư viện', (tester) async {
    await openAt(tester, '/projects/abc');
    expect(find.text('Thư viện bài nghe'), findsOneWidget);
  });

  testWidgets('không lưu được tiêu đề thì báo, sửa tiếp thì lưu lại', (
    tester,
  ) async {
    final projects = ProjectRepository(db);
    final project = await runDb(
      tester,
      () => projects.create(
        title: 'Hotel',
        type: ProjectType.passage,
        accent: ProjectAccent.us,
      ),
    );
    await openAt(tester, AppRoutes.editor(project.id));
    await runDb(
      tester,
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE UPDATE ON projects '
        "BEGIN SELECT RAISE(ABORT, 'x'); END",
      ),
    );
    await tester.enterText(find.byType(EditableText).first, 'Airport');
    await settle(tester);
    expect(find.text('Chưa lưu được tiêu đề, hãy sửa lại'), findsOneWidget);

    await runDb(tester, () => db.customStatement('DROP TRIGGER full'));
    await tester.enterText(find.byType(EditableText).first, 'Airport 2');
    await settle(tester);
    expect(find.text('Chưa lưu được tiêu đề, hãy sửa lại'), findsNothing);
    final saved = await runDb(tester, () => projects.findById(project.id));
    expect(saved!.title, 'Airport 2');
  });
}
