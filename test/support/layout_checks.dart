import 'package:flutter_test/flutter_test.dart';

/// Vẽ một giây khung hình. Dùng thay `pumpAndSettle` ở màn đọc stream Drift
/// hoặc có hoạt ảnh lặp vô hạn.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
