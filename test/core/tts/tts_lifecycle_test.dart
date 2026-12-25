import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/fakes.dart';

/// Android gửi tín hiệu này mỗi lần bấm Home (`TRIM_MEMORY_UI_HIDDEN`), không
/// chỉ khi thiếu bộ nhớ.
Future<void> _memoryPressure(WidgetTester tester) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.system.name,
      SystemChannels.system.codec.encodeMessage({'type': 'memoryPressure'}),
      (_) {},
    );

void main() {
  // Trên máy ảo thấy cả hai thứ tự.
  for (final pressureFirst in [true, false]) {
    testWidgets('bấm Home rồi quay lại dưới 5 phút thì giữ model, '
        'memoryPressure tới ${pressureFirst ? 'trước' : 'sau'} hidden', (
      tester,
    ) async {
      final port = ReceivePort();
      final events = <Object?>[];
      port.listen(events.add);
      final container = ProviderContainer(
        overrides: [
          voicePackDownloadsProvider.overrideWithValue(
            FakeVoicePackDownloads(),
          ),
          ttsBackendsProvider.overrideWithValue(
            (_) async => FakeTtsBackendSpec(port.sendPort),
          ),
        ],
      );
      Future<void> speak() async => tester.runAsync(
        () => container.read(ttsEngineProvider).synthesize('Hi.', voiceId: 'v'),
      );
      Future<void> settleIsolate() => tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      void go(AppLifecycleState state) =>
          tester.binding.handleAppLifecycleStateChanged(state);

      await speak();
      go(AppLifecycleState.inactive);
      if (pressureFirst) await _memoryPressure(tester);
      go(AppLifecycleState.hidden);
      go(AppLifecycleState.paused);
      if (!pressureFirst) await _memoryPressure(tester);
      await tester.pump(const Duration(minutes: 4));
      await settleIsolate();
      go(AppLifecycleState.hidden);
      go(AppLifecycleState.inactive);
      go(AppLifecycleState.resumed);
      await speak();
      expect(events, isNot(contains('dispose fake')));
      expect(events.where((event) => event == 'load fake'), hasLength(1));

      container.dispose();
      await settleIsolate();
      port.close();
    });
  }

  testWidgets('app vào nền quá 5 phút thì giải phóng model', (tester) async {
    final port = ReceivePort();
    final events = <Object?>[];
    port.listen(events.add);
    final container = ProviderContainer(
      overrides: [
        voicePackDownloadsProvider.overrideWithValue(FakeVoicePackDownloads()),
        ttsBackendsProvider.overrideWithValue(
          (_) async => FakeTtsBackendSpec(port.sendPort),
        ),
      ],
    );
    Future<void> speak() async => tester.runAsync(
      () => container.read(ttsEngineProvider).synthesize('Hi.', voiceId: 'v'),
    );
    // Đủ để isolate TTS kịp trả lời; đồng hồ của app do pump điều khiển.
    Future<void> settleIsolate() => tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    void go(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    const toBackground = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    const toForeground = [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];

    await speak();
    go(toBackground);
    await tester.pump(const Duration(minutes: 4, seconds: 59));
    go(toForeground);
    await tester.pump(const Duration(minutes: 10));
    await settleIsolate();
    expect(events, isNot(contains('dispose fake')));

    go(toBackground);
    await tester.pump(const Duration(minutes: 5));
    await settleIsolate();
    expect(events, contains('dispose fake'));

    go(toForeground);
    await speak();
    expect(events.where((event) => event == 'load fake'), hasLength(2));

    container.dispose();
    await settleIsolate();
    expect(events.where((event) => event == 'dispose fake'), hasLength(2));
    port.close();
  });
}
