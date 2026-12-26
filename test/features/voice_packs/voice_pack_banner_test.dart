import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';

const _pack = VoicePack.standard;
const _total = 90000000;

void main() {
  late FakeVoicePackDownloads downloads;

  Future<void> open(WidgetTester tester, VoicePackStatus status) async {
    downloads = FakeVoicePackDownloads(status);
    await pumpApp(tester, downloads: downloads);
  }

  Future<void> change(WidgetTester tester, VoicePackStatus status) async {
    downloads.change(status);
    await settle(tester);
  }

  testWidgets('đang tải: phần trăm, dung lượng, thời gian và nút tạm dừng', (
    tester,
  ) async {
    await open(
      tester,
      const VoicePackDownloading(
        _pack,
        0.429,
        totalBytes: _total,
        timeRemaining: Duration(seconds: 70),
      ),
    );
    expect(find.text('Đang tải giọng đọc 42%'), findsOneWidget);
    expect(
      find.text('Gói Chuẩn · 38 / 90 MB · còn khoảng 1 phút'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Bạn có thể soạn đoạn văn hoặc hội thoại ngay'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.429,
    );
    await tester.tap(find.byTooltip('Tạm dừng tải'));
    expect(downloads.calls, ['pause']);
  });

  testWidgets('mất mạng: báo tạm dừng, có mạng lại thì tiếp tục', (
    tester,
  ) async {
    await open(tester, const VoicePackDownloading(_pack, 0.4));
    await change(
      tester,
      const VoicePackPaused(
        _pack,
        0.4,
        wait: DownloadWait.network,
        totalBytes: _total,
      ),
    );
    expect(find.text('Tạm dừng – chờ mạng'), findsOneWidget);
    expect(find.text('Gói Chuẩn · 36 / 90 MB'), findsOneWidget);

    await change(tester, const VoicePackDownloading(_pack, 0.41));
    expect(find.text('Đang tải giọng đọc 41%'), findsOneWidget);
  });

  testWidgets('chỉ có dữ liệu di động: nói rõ cần Wi-Fi, bấm để chọn lại', (
    tester,
  ) async {
    await open(
      tester,
      const VoicePackPaused(
        _pack,
        0.4,
        wait: DownloadWait.wifi,
        totalBytes: _total,
      ),
    );
    expect(find.text('Tạm dừng – chờ mạng'), findsOneWidget);
    await tester.tap(find.text('Gói Chuẩn · 36 / 90 MB · cần Wi-Fi'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
  });

  testWidgets('tự tạm dừng thì có nút tải tiếp', (tester) async {
    await open(tester, const VoicePackPaused(_pack, 0.4));
    expect(find.text('Đã tạm dừng tải'), findsOneWidget);
    await tester.tap(find.byTooltip('Tải tiếp'));
    expect(downloads.calls, ['resume']);
  });

  for (final (status, message) in [
    (
      const VoicePackFailed(_pack, VoicePackError.corrupted),
      'File tải về bị hỏng, thử lại',
    ),
    (
      const VoicePackFailed(
        _pack,
        VoicePackError.notEnoughSpace,
        missingMb: 75,
      ),
      'Máy thiếu chỗ. Cần thêm 75 MB trống để tải gói Chuẩn.',
    ),
    (
      const VoicePackFailed(_pack, VoicePackError.connection),
      'Chưa tải được giọng đọc. Kiểm tra mạng rồi thử lại.',
    ),
    (
      const VoicePackFailed(_pack, VoicePackError.notConfigured),
      'Bản app này chưa có nơi tải giọng đọc. Hãy cập nhật app.',
    ),
  ]) {
    testWidgets('lỗi ${status.error.name}: có thông báo và nút thử lại', (
      tester,
    ) async {
      await open(tester, status);
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      expect(downloads.calls, ['retry']);
    });
  }

  testWidgets('cài xong khi đang ở tab khác: vẫn báo, banner biến mất', (
    tester,
  ) async {
    await open(tester, const VoicePackDownloading(_pack, 1));
    await change(tester, const VoicePackInstalling(_pack));
    expect(find.text('Đang cài giọng đọc'), findsOneWidget);
    await tester.tap(find.text('Cài đặt').first);
    await settle(tester);

    await change(tester, const VoicePackReady(voiceCount: 28));
    expect(find.text('Đã sẵn sàng 28 giọng đọc'), findsOneWidget);

    await tester.tap(find.text('Thư viện').first);
    await settle(tester);
    expect(find.text('Đang cài giọng đọc'), findsNothing);
    expect(find.text('Chưa có giọng đọc'), findsNothing);
  });

  testWidgets('mở app khi đã có giọng thì không báo gì', (tester) async {
    await open(tester, const VoicePackReady(voiceCount: 28));
    expect(find.textContaining('Đã sẵn sàng'), findsNothing);
    expect(find.text('Chưa có giọng đọc'), findsNothing);
  });
}
