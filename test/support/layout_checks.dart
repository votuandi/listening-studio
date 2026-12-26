import 'package:flutter_test/flutter_test.dart';

import 'patience.dart';

/// Chờ việc ở isolate thật xong cho tới khi thấy [finder]. Đồng hồ giả của
/// widget test không làm isolate chạy.
Future<void> settleUntil(WidgetTester tester, Finder finder) async {
  final patience = Patience();
  while (finder.evaluate().isEmpty && !patience.isOver) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(finder, findsWidgets);
}

/// Vẽ một giây khung hình. Dùng thay `pumpAndSettle` ở màn đọc stream Drift
/// hoặc có hoạt ảnh lặp vô hạn.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
