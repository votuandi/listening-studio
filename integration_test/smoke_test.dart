import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'common/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mở app flavor dev thấy tên "Listening Studio (dev)"', (
    tester,
  ) async {
    await openApp(tester);

    expect(find.text('Listening Studio (dev)'), findsOneWidget);
  });
}
