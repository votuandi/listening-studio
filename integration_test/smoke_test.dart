import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mở app flavor dev vào Thư viện trống', (tester) async {
    await openApp(tester);

    expect(tester.widget<Title>(find.byType(Title)).title, Flavor.dev.appName);
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
  });
}
