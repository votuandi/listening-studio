import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/pump_app.dart';

class _FakeEngine extends Fake implements TtsEngine {
  final texts = <String>[];
  Completer<PcmAudio>? current;

  @override
  Future<PcmAudio> synthesize(
    String text, {
    required String voiceId,
    double speed = 1,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) {
    texts.add(text);
    return (current = Completer()).future;
  }
}

class _FakePlayer extends Fake implements PcmPlayer {
  int played = 0;

  @override
  Future<bool> play(PcmAudio audio) async {
    played++;
    return true;
  }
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
        pcmPlayerProvider.overrideWith((ref) => player),
      ],
    );
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thử chuẩn hoá văn bản'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử chuẩn hoá văn bản'));
    await tester.pumpAndSettle();
  }

  testWidgets('hiện từng câu với bản đọc, nghe được từng câu', (tester) async {
    await open(tester);
    await tester.enterText(
      find.byType(TextField),
      'The tickets cost £12.50 and the show starts at 7:30pm. '
      'Mr. Tuan paid 50%.',
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The tickets cost twelve pounds fifty and the show starts at seven '
        'thirty p.m.',
      ),
      findsOneWidget,
    );
    expect(find.text('Mr. Tuan paid 50%.'), findsOneWidget);

    await tester.tap(find.byTooltip('Nghe câu 2'));
    await tester.pump();
    expect(engine.texts, ['Mister Tuan paid fifty percent.']);
    engine.current!.complete(
      PcmAudio(fakeAudio('x').samples, unknownWords: const ['Zorblax']),
    );
    await tester.pumpAndSettle();
    expect(player.played, 1);
    expect(find.text('Từ lạ, hãy nghe lại: Zorblax'), findsOneWidget);
  });

  testWidgets('lỗi hiện bằng tiếng Việt, bấm lại được', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Nghe câu 1'));
    await tester.pump();
    engine.current!.completeError(const TtsVoiceUnavailableException());
    await tester.pumpAndSettle();
    expect(find.text('Chưa cài gói có giọng này'), findsOneWidget);
    await tester.tap(find.byTooltip('Nghe câu 1'));
    expect(engine.texts, hasLength(2));
  });

  testWidgets('màn 320 dp, chữ gấp đôi: không tràn', (tester) async {
    setScreen(tester, const Size(320, 640), textScale: 2);
    await open(tester);
    expect(tester.takeException(), isNull);
  });
}
