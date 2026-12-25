import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/asset_player.dart';
import 'package:listening_studio/core/device/device_memory.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';

const _recommended = 'Đề xuất cho máy của bạn';
const _dialogTitle = 'Tải khoảng 90MB qua 4G?';
const _libraryTitle = 'Thư viện bài nghe';

late FakeAssetPlayer _player;
late FakeNetworkMonitor _network;
late FakeVoicePackDownloads _downloads;

/// Mở màn chọn gói từ banner ở Thư viện.
Future<void> _open(
  WidgetTester tester, {
  int? ramMb = 6000,
  NetworkType network = NetworkType.wifi,
  bool fromOnboarding = false,
  FakeUiPreferences? preferences,
  LoadModelManifest? loadManifest,
}) async {
  _player = FakeAssetPlayer();
  _network = FakeNetworkMonitor(network);
  _downloads = FakeVoicePackDownloads();
  await pumpApp(
    tester,
    downloads: _downloads,
    loadManifest: loadManifest ?? () async => const ModelManifest([]),
    preferences:
        preferences ?? FakeUiPreferences(voicePackPostponed: !fromOnboarding),
    overrides: <Override>[
      deviceRamMbProvider.overrideWith((ref) async => ramMb),
      networkMonitorProvider.overrideWithValue(_network),
      assetPlayerProvider.overrideWith((ref) {
        ref.onDispose(_player.dispose);
        return _player;
      }),
    ],
  );
  await tester.tap(find.text(fromOnboarding ? 'Bỏ qua' : 'Tải ngay'));
  await tester.pumpAndSettle();
  expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
}

/// Mọi dạng thẻ ở đầu Thư viện, chuỗi dài nhất của mỗi dạng.
const _libraryStatuses = <VoicePackStatus>[
  VoicePackQueued(VoicePack.standard, wait: DownloadWait.network),
  VoicePackDownloading(
    VoicePack.standard,
    0.42,
    totalBytes: 109000000,
    timeRemaining: Duration(minutes: 12),
  ),
  VoicePackPaused(
    VoicePack.standard,
    0.42,
    wait: DownloadWait.wifi,
    totalBytes: 109000000,
  ),
  VoicePackPaused(VoicePack.standard, 0.42, totalBytes: 109000000),
  VoicePackInstalling(VoicePack.standard),
  VoicePackFailed(
    VoicePack.standard,
    VoicePackError.notEnoughSpace,
    missingMb: 1234,
  ),
];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('mỗi gói hiện dung lượng, số giọng, accent và nút nghe mẫu', (
    tester,
  ) async {
    await _open(tester);
    for (final text in [
      'Chuẩn',
      '~90 MB',
      '28 giọng',
      'Mỹ + Anh',
      'Nhẹ',
      '~25 MB',
      '8 giọng',
      'Mỹ',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Nghe mẫu'), findsNWidgets(2));
  });

  group('nghe mẫu', () {
    testWidgets('phát đúng file, phát hết thì nút trở lại', (tester) async {
      await _open(tester);
      expect(_player.prepared, [VoicePack.standard.sampleAsset]);
      await _tap(tester, find.text('Nghe mẫu').first);
      expect(_player.played, [VoicePack.standard.sampleAsset]);
      expect(find.text('Dừng'), findsOneWidget);

      _player.finish();
      await tester.pumpAndSettle();
      expect(find.text('Dừng'), findsNothing);
    });

    testWidgets('bấm gói kia thì chuyển sang, bấm Dừng thì dừng', (
      tester,
    ) async {
      await _open(tester);
      await _tap(tester, find.text('Nghe mẫu').first);
      await _tap(tester, find.text('Nghe mẫu'));
      expect(_player.played.last, VoicePack.light.sampleAsset);
      expect(find.text('Dừng'), findsOneWidget);
      expect(_player.isPlaying, isTrue);

      await _tap(tester, find.text('Dừng'));
      expect(_player.isPlaying, isFalse);
      expect(find.text('Nghe mẫu'), findsNWidgets(2));
    });

    testWidgets('lỗi thì báo và cho bấm lại', (tester) async {
      await _open(tester);
      await _tap(tester, find.text('Nghe mẫu').first);
      _player.fail();
      await tester.pumpAndSettle();
      expect(find.text('Không phát được câu mẫu'), findsOneWidget);
      expect(find.text('Nghe mẫu'), findsNWidgets(2));
    });

    testWidgets('rời màn hình thì tắt tiếng', (tester) async {
      await _open(tester);
      await _tap(tester, find.text('Nghe mẫu').first);
      await _tap(tester, find.text('Để sau'));
      expect(_player.disposed, isTrue);
    });
  });

  for (final (ramMb, shown) in [(2800, true), (3800, false), (null, false)]) {
    testWidgets('máy báo $ramMb MB RAM: nhãn đề xuất $shown', (tester) async {
      await _open(tester, ramMb: ramMb);
      expect(find.text(_recommended), shown ? findsOneWidget : findsNothing);
      if (!shown) return;
      // Nhãn nằm trên thẻ Nhẹ, tức là dưới thẻ Chuẩn.
      expect(
        tester.getTopLeft(find.text(_recommended)).dy,
        greaterThan(tester.getBottomLeft(find.text('~90 MB')).dy),
      );
    });
  }

  group('tải', () {
    testWidgets('Wi-Fi: vào Thư viện ngay, ghi nhận gói đang chọn', (
      tester,
    ) async {
      await _open(tester, fromOnboarding: true);
      await _tap(tester, find.text('Nhẹ'));
      await _tap(tester, find.text('Tải gói Nhẹ · 25 MB'));

      expect(find.text(_libraryTitle), findsOneWidget);
      expect(find.text('Đang chờ tải gói Nhẹ'), findsOneWidget);
      expect(find.text('Chưa có giọng đọc'), findsNothing);
      expect(_downloads.requests, [
        (pack: VoicePack.light, allowMobile: false),
      ]);
    });

    for (final network in [NetworkType.offline, NetworkType.unknown]) {
      testWidgets('mạng ${network.name}: không tự cho dùng dữ liệu di động', (
        tester,
      ) async {
        await _open(tester, network: network);
        await _tap(tester, find.text('Tải gói Chuẩn · 90 MB'));
        expect(_downloads.requests, [
          (pack: VoicePack.standard, allowMobile: false),
        ]);
      });
    }

    for (final (button, allowMobile) in [
      ('Tải ngay', true),
      ('Chờ Wi-Fi', false),
    ]) {
      testWidgets('dữ liệu di động: cảnh báo rồi chọn $button', (tester) async {
        await _open(tester, network: NetworkType.mobile);
        expect(
          find.textContaining('Đang dùng dữ liệu di động.'),
          findsOneWidget,
        );
        await _tap(tester, find.text('Tải gói Chuẩn · 90 MB'));
        expect(find.text(_dialogTitle), findsOneWidget);
        expect(_downloads.requests, isEmpty);

        await _tap(tester, find.text(button));
        expect(find.text(_libraryTitle), findsOneWidget);
        expect(_downloads.requests, [
          (pack: VoicePack.standard, allowMobile: allowMobile),
        ]);
      });
    }

    testWidgets('đóng cảnh báo mà không chọn thì chưa tải', (tester) async {
      await _open(tester, network: NetworkType.mobile);
      await _tap(tester, find.text('Tải gói Chuẩn · 90 MB'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(_dialogTitle), findsNothing);
      expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
      expect(_downloads.requests, isEmpty);
    });

    testWidgets('mạng đổi từ Wi-Fi sang di động thì vẫn cảnh báo', (
      tester,
    ) async {
      await _open(tester);
      expect(find.textContaining('Đang dùng Wi-Fi.'), findsOneWidget);
      _network.change(NetworkType.mobile);
      await tester.pumpAndSettle();
      expect(find.textContaining('Đang dùng dữ liệu di động.'), findsOneWidget);
      await _tap(tester, find.text('Tải gói Chuẩn · 90 MB'));
      expect(find.text(_dialogTitle), findsOneWidget);
    });
  });

  testWidgets('Để sau: vào Thư viện có banner, bấm banner mở lại màn chọn', (
    tester,
  ) async {
    final preferences = FakeUiPreferences();
    await _open(tester, fromOnboarding: true, preferences: preferences);
    await _tap(tester, find.text('Để sau'));

    expect(preferences.voicePackPostponed, isTrue);
    expect(find.text(_libraryTitle), findsOneWidget);
    expect(find.text('Chưa có giọng đọc'), findsOneWidget);

    await _tap(tester, find.text('Tải ngay'));
    expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
    expect(find.text('Có thể đổi sau trong Cài đặt'), findsOneWidget);
  });

  testWidgets('Để sau bỏ yêu cầu đang chờ', (tester) async {
    await _open(tester, network: NetworkType.mobile);
    await _tap(tester, find.text('Tải gói Chuẩn · 90 MB'));
    await _tap(tester, find.text('Chờ Wi-Fi'));
    _downloads.change(
      const VoicePackQueued(VoicePack.standard, wait: DownloadWait.wifi),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Chờ Wi-Fi để tải gói Chuẩn'));
    await _tap(tester, find.text('Để sau'));
    expect(_downloads.calls, ['cancelRequest']);
    expect(find.text('Chưa có giọng đọc'), findsOneWidget);
  });

  testWidgets('dung lượng và số giọng lấy từ manifest', (tester) async {
    await _open(
      tester,
      network: NetworkType.mobile,
      loadManifest: () async => ModelManifest([
        ModelPackage.fromJson({
          'id': VoicePack.standard.modelId,
          'version': '1',
          'url': 'https://example.com/a.zip',
          'sha256': '0' * 64,
          'size': 108200000,
          'voices': [
            for (var i = 0; i < 27; i++) {'id': 'v$i'},
          ],
        }),
      ]),
    );
    expect(find.text('~109 MB'), findsOneWidget);
    expect(find.text('27 giọng'), findsOneWidget);
    expect(find.text('~25 MB'), findsOneWidget);
    await _tap(tester, find.text('Tải gói Chuẩn · 109 MB'));
    expect(find.text('Tải khoảng 109MB qua 4G?'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    void setBrightness(WidgetTester tester) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    }

    testWidgets('nền ${brightness.name}: chữ đủ tương phản', (tester) async {
      setScreen(tester, const Size(390, 844));
      setBrightness(tester);
      await _open(tester, ramMb: 2800, network: NetworkType.mobile);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await _tap(tester, find.text('Tải gói Chuẩn · 90 MB'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await _tap(tester, find.text('Chờ Wi-Fi'));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      for (final status in _libraryStatuses) {
        _downloads.change(status);
        await settle(tester);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    });

    testWidgets('màn hẹp, chữ gấp đôi, nền ${brightness.name}: không tràn', (
      tester,
    ) async {
      setScreen(tester, const Size(320, 640), textScale: 2);
      setBrightness(tester);
      await _open(tester, ramMb: 2800, network: NetworkType.mobile);

      Future<void> check(String where) async {
        expect(tester.takeException(), isNull, reason: where);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await check('đầu màn');
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      await check('cuối màn');
      await _tap(tester, find.textContaining('Tải gói Chuẩn'));
      await check('cảnh báo 4G');
      await _tap(tester, find.text('Chờ Wi-Fi'));
      await check('Thư viện');
      for (final status in _libraryStatuses) {
        _downloads.change(status);
        // Thẻ đang cài có hoạt ảnh lặp vô hạn.
        await settle(tester);
        await check('$status');
      }
    });
  }
}
