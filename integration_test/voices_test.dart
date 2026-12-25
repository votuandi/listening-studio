import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/voices/voice_tile.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  List<String> names(WidgetTester tester) => [
    for (final tile in tester.widgetList<VoiceTile>(find.byType(VoiceTile)))
      tile.voice.name,
  ];

  /// Danh sách đọc stream Drift nên không dùng pumpAndSettle.
  Future<void> openVoices(WidgetTester tester) async {
    await tester.tap(find.text('Giọng đọc'));
    await waitFor(tester, find.byType(VoiceTile));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('chưa có gói: nút tải mở màn chọn gói', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Giọng đọc'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có giọng đọc nào'), findsOneWidget);
    await tester.tap(find.text('Tải giọng đọc'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
  });

  testWidgets('bộ lọc và giọng yêu thích còn sau khi mở lại app', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('voices_test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/app.sqlite');
    final before = (await StoredUiPreferences.load()).voiceFilter;
    addTearDown(
      () async => (await StoredUiPreferences.load()).saveVoiceFilter(before),
    );
    await (await StoredUiPreferences.load()).saveVoiceFilter(
      const VoiceFilter(),
    );
    Future<void> open() async {
      await openApp(
        tester,
        openConnection: () => NativeDatabase(file),
        preferences: _Onboarded(await StoredUiPreferences.load()),
        downloads: const _Installed(VoicePack.standard),
      );
      await openVoices(tester);
    }

    await open();
    expect(names(tester), hasLength(10));
    await press(tester, find.widgetWithText(FilterChip, 'Anh'));
    await press(tester, find.widgetWithText(FilterChip, 'Nam'));
    expect(names(tester), ['George', 'Fable']);
    await press(tester, find.byTooltip('Yêu thích Fable'));
    await waitFor(tester, find.text('YÊU THÍCH'));

    await open();
    expect(names(tester), ['Fable', 'George']);
    expect(find.text('YÊU THÍCH'), findsOneWidget);
  });

  testWidgets(
    'model thật: nghe thử, đổi giọng khi đang phát, sang tab khác thì dừng',
    (tester) async {
      final store = await openStore();
      await installPack(store, VoicePack.standard);
      await openApp(
        tester,
        downloads: const _Installed(VoicePack.standard),
        ttsBackends: installedPackBackends(() async => store),
      );
      await openVoices(tester);
      final player = ProviderScope.containerOf(
        tester.element(find.byType(VoiceTile).first),
      ).read(pcmPlayerProvider);
      Future<void> waitPlaying(String voice) async {
        await waitUntil(
          tester,
          () => player.isPlaying,
          () => '$voice không phát',
          timeout: const Duration(minutes: 2),
        );
        expect(find.byTooltip('Dừng $voice'), findsOneWidget);
        final start = player.position;
        await waitUntil(
          tester,
          () => player.position > start + const Duration(milliseconds: 300),
          () => '$voice: vị trí phát không tiến, ${player.position}',
        );
      }

      // Câu mẫu, rồi đổi giọng giữa chừng: giọng cũ im ngay.
      await press(tester, find.byTooltip('Nghe Emma'));
      await waitPlaying('Emma');
      await press(tester, find.byTooltip('Nghe George'));
      expect(player.isPlaying, isFalse);
      expect(find.byTooltip('Nghe Emma'), findsOneWidget);
      await waitPlaying('George');

      // Sang tab khác thì vị trí phát đứng yên.
      await tester.tap(find.text('Thư viện'));
      await waitUntil(tester, () => !player.isPlaying, () => 'vẫn phát');
      final stopped = player.position;
      await tester.pump(const Duration(milliseconds: 500));
      expect(player.position, stopped);

      // Câu tự nhập có giờ, phát tới hết rồi nút trở lại như cũ.
      await openVoices(tester);
      await tester.enterText(
        find.byType(TextField),
        'The train leaves at 7:45.',
      );
      // Danh sách tự cuộn về con trỏ và bỏ qua cú chạm trong lúc đó.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await press(tester, find.byTooltip('Nghe George'));
      await waitPlaying('George');
      await waitUntil(tester, () => !player.isPlaying, () => 'không phát hết');
      expect(player.position, greaterThan(const Duration(seconds: 1)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip('Nghe George'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    },
    skip: !hasModelPacks,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

/// Bộ lọc lưu thật trên máy, còn phần giới thiệu coi như đã qua.
class _Onboarded implements UiPreferences {
  const _Onboarded(this._stored);

  final UiPreferences _stored;

  @override
  bool get voicePackPostponed => true;

  @override
  Future<void> postponeVoicePack() async {}

  @override
  VoiceFilter get voiceFilter => _stored.voiceFilter;

  @override
  Future<void> saveVoiceFilter(VoiceFilter filter) =>
      _stored.saveVoiceFilter(filter);
}

/// Máy đã cài [pack] và không tải gì.
class _Installed implements VoicePackDownloads {
  const _Installed(this.pack);

  final VoicePack pack;

  @override
  Set<VoicePack> get installed => {pack};

  @override
  VoicePackStatus get status => const VoicePackReady();

  @override
  Stream<VoicePackStatus> get changes => const Stream.empty();

  @override
  Future<void> request(VoicePack pack, {required bool allowMobile}) async {}

  @override
  Future<void> cancelRequest() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> retry() async {}
}
