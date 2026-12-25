import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'common/app.dart';

const _postponedKey = 'voice_pack_postponed';

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) fail('Không thấy $finder');
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Bấm nghe câu mẫu gói Chuẩn và chờ phát xong.
Future<Duration> _playSample(WidgetTester tester) async {
  final elapsed = Stopwatch()..start();
  await tester.tap(find.text('Nghe mẫu').first);
  await _waitFor(tester, find.text('Dừng'));
  while (find.text('Dừng').evaluate().isNotEmpty) {
    if (elapsed.elapsed > const Duration(seconds: 15)) fail('Phát không dứt');
    await tester.pump(const Duration(milliseconds: 20));
  }
  return elapsed.elapsed;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final store = SharedPreferencesAsync();
  bool? original;

  setUp(() async {
    original = await store.getBool(_postponedKey);
    await store.remove(_postponedKey);
  });
  // Trả lại cờ của bản dev đang cài.
  tearDown(() async {
    await store.remove(_postponedKey);
    if (original case final value?) await store.setBool(_postponedKey, value);
  });

  testWidgets('lần đầu: giới thiệu, nghe mẫu, Để sau; mở lại vào Thư viện', (
    tester,
  ) async {
    await openApp(tester, preferences: await StoredUiPreferences.load());
    expect(find.text('Tạo bài nghe tiếng Anh trong 1 phút'), findsOneWidget);

    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn gói giọng đọc'), findsOneWidget);

    // Bấm ngay khi câu mẫu có thể còn đang nạp, rồi nghe lại lần nữa.
    for (var i = 0; i < 2; i++) {
      final elapsed = await _playSample(tester);
      // Số của máy ảo chỉ để tham khảo; độ trễ thật đo trên máy thật.
      debugPrint('Nghe mẫu lần ${i + 1}: ${elapsed.inMilliseconds} ms');
      // Câu mẫu gói Chuẩn dài 2,2 giây: ngắn hơn là bị cắt.
      expect(elapsed, greaterThan(const Duration(seconds: 2)));
      expect(find.text('Không phát được câu mẫu'), findsNothing);
    }

    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có giọng đọc'), findsOneWidget);
    while (await store.getBool(_postponedKey) != true) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    await openApp(tester, preferences: await StoredUiPreferences.load());
    expect(find.text('Thư viện bài nghe'), findsOneWidget);
    await tester.tap(find.text('Tải ngay'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
  });
}
