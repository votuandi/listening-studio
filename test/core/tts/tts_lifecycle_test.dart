import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';

import '../../support/fake_tts_backend.dart';

void main() {
  testWidgets(
    'app vào nền quá 5 phút hoặc máy thiếu bộ nhớ thì giải phóng model',
    (tester) async {
      final port = ReceivePort();
      final events = <Object?>[];
      port.listen(events.add);
      final container = ProviderContainer(
        overrides: [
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

      // Cảnh báo thật của hệ điều hành đi qua kênh này.
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.system.name,
        SystemChannels.system.codec.encodeMessage({'type': 'memoryPressure'}),
        (_) {},
      );
      await settleIsolate();
      expect(events.where((event) => event == 'dispose fake'), hasLength(2));

      await speak();
      container.dispose();
      await settleIsolate();
      expect(events.where((event) => event == 'dispose fake'), hasLength(3));
      port.close();
    },
  );
}
