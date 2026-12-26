import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/pump_app.dart';

/// Engine giả: mỗi câu chờ đến khi test gọi [finish] hoặc [fail].
class _FakeEngine implements TtsEngine {
  final requests = <({String text, String voiceId, TtsPriority priority})>[];
  final _cancelled = <String>{};
  Completer<PcmAudio>? _current;

  void finish() => _current!.complete(fakeAudio('x' * 24000));
  void fail(TtsException error) => _current!.completeError(error);

  @override
  Future<PcmAudio> synthesize(
    String text, {
    required String voiceId,
    double speed = 1,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) async {
    if (_cancelled.contains(jobId)) throw const TtsCancelledException();
    requests.add((text: text, voiceId: voiceId, priority: priority));
    return (_current = Completer()).future;
  }

  @override
  void cancel(String jobId) => _cancelled.add(jobId);

  @override
  Future<void> releaseRemoved() async {}

  @override
  void enterBackground() {}

  @override
  void enterForeground() {}

  @override
  Future<void> close() async {}
}

class _FakePlayer implements PcmPlayer {
  final played = <PcmAudio>[];
  bool broken = false;
  bool disposed = false;

  @override
  bool get isPlaying => false;

  @override
  Duration get position => Duration.zero;

  @override
  Future<bool> play(PcmAudio audio) async {
    if (broken || disposed) throw Exception('hỏng');
    played.add(audio);
    return true;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  late _FakeEngine engine;
  late _FakePlayer player;

  setUp(() {
    engine = _FakeEngine();
    player = _FakePlayer();
  });

  Future<void> open(WidgetTester tester) async {
    await pumpApp(
      tester,
      flavor: Flavor.dev,
      overrides: [
        ttsEngineProvider.overrideWithValue(engine),
        // Giữ autoDispose như player thật: không ai theo dõi là bị huỷ.
        pcmPlayerProvider.overrideWith((ref) {
          ref.onDispose(player.dispose);
          return player;
        }),
      ],
    );
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thử giọng đọc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử giọng đọc'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('đọc câu mẫu bằng bf_emma: phát và hiện thời gian, RTF', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Đọc');
    expect(engine.requests, [
      (
        text: 'Hello, my name is Anna.',
        voiceId: 'bf_emma',
        priority: TtsPriority.preview,
      ),
    ]);
    final button = find.widgetWithText(AppButton, 'Đang tạo…');
    expect(tester.widget<AppButton>(button).onPressed, isNull);

    // Model thật mất vài giây; trình phát phải còn sống khi đọc xong.
    await tester.pump(const Duration(seconds: 3));
    expect(player.disposed, isFalse);
    engine.finish();
    await tester.pumpAndSettle();
    expect(player.played.single.durationMs, 1000);
    expect(
      find.textContaining(RegExp(r'^Tạo trong \d+ ms, dài 1000 ms, RTF \d')),
      findsOneWidget,
    );
  });

  testWidgets('chữ gõ vào đi qua bước chuẩn hoá', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'It costs £20.');
    await tap(tester, 'Đọc');
    expect(engine.requests.single.text, 'It costs twenty pounds.');
  });

  testWidgets('lỗi hiện bằng tiếng Việt, bấm lại được', (tester) async {
    await open(tester);
    for (final (error, message) in [
      (const TtsNothingToReadException(), 'Chưa có chữ nào để đọc'),
      (
        const TtsUnreadableWordsException(['Huệ', '9']),
        'Chưa đọc được: Huệ, 9',
      ),
      (
        const TtsTextTooLongException(),
        'Câu quá dài, hãy tách thành nhiều câu',
      ),
      (const TtsVoiceUnavailableException(), 'Chưa cài gói có giọng này'),
      (const TtsFailedException('x'), 'Không tạo được giọng đọc, thử lại'),
    ]) {
      await tap(tester, 'Đọc');
      engine.fail(error);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    }
    expect(player.played, isEmpty);

    player.broken = true;
    await tap(tester, 'Đọc');
    engine.finish();
    await tester.pumpAndSettle();
    expect(find.text('Đã tạo xong nhưng không phát được'), findsOneWidget);
  });

  testWidgets('huỷ stress test ở câu 20: câu đó đọc xong rồi mới dừng', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Stress test 50 câu');
    for (var i = 0; i < 19; i++) {
      engine.finish();
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('Đã tạo 19/50 câu'), findsOneWidget);
    await tap(tester, 'Huỷ');
    engine.finish();
    await tester.pumpAndSettle();
    expect(engine.requests, hasLength(20));
    expect(find.text('Đã huỷ ở câu 21/50'), findsOneWidget);
    expect(find.text('Stress test 50 câu'), findsOneWidget);
  });

  testWidgets('stress test chạy đủ 50 câu, kéo thả được trong lúc chạy', (
    tester,
  ) async {
    setScreen(tester, const Size(390, 1400));
    await open(tester);
    await tap(tester, 'Stress test 50 câu');
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Câu 1'), lessThan(top('Câu 2')));
    final drag = await tester.startGesture(
      tester.getCenter(find.text('Câu 1')),
    );
    await tester.pump(const Duration(seconds: 1));
    await drag.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 100));
    await drag.moveBy(const Offset(0, 40));
    await tester.pumpAndSettle();
    await drag.up();
    await tester.pumpAndSettle();
    expect(top('Câu 1'), greaterThan(top('Câu 2')));

    for (var i = 0; i < 50; i++) {
      engine.finish();
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(engine.requests, hasLength(50));
    expect(find.text('Đã tạo đủ 50 câu'), findsOneWidget);
  });

  testWidgets('rời trang thì dừng stress test', (tester) async {
    await open(tester);
    await tap(tester, 'Stress test 50 câu');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(player.disposed, isTrue);
    engine.finish();
    await tester.pumpAndSettle();
    expect(engine.requests, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bản prod: không có trang, không có lối vào', (tester) async {
    await pumpApp(tester);
    GoRouter.of(tester.element(find.byType(NavigationBar))).go('/dev/tts');
    await tester.pumpAndSettle();
    expect(find.text('Chưa có bài nghe nào'), findsOneWidget);
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    expect(find.text('Thử giọng đọc'), findsNothing);
  });

  testWidgets('màn 320 dp, chữ gấp đôi: không tràn', (tester) async {
    setScreen(tester, const Size(320, 640), textScale: 2);
    await open(tester);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });
}
