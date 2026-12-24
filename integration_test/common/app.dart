import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';

/// Mở app cho một integration test. Mọi tệp trong `integration_test/` mở app
/// qua hàm này để US-05 thay DB trong bộ nhớ ở đúng một chỗ.
Future<void> openApp(WidgetTester tester) async {
  await tester.pumpWidget(const ProviderScope(child: App()));
  await tester.pumpAndSettle();
}
