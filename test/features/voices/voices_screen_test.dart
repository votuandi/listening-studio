import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/core/tts/tts_engine.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/voices/voice_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_tts_backend.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _sample = "Hello, I'm Emma. Welcome to today's listening lesson.";

/// Engine giả: mỗi câu chờ đến khi test hoàn tất. Huỷ không ngắt câu đang đọc,
/// giống engine thật.
class _FakeEngine implements TtsEngine {
  final requests =
      <
        ({String text, String voiceId, String? jobId, Completer<PcmAudio> done})
      >[];
  final cancelled = <String>{};

  void finish([int? index, List<String> unknownWords = const []]) =>
      requests[index ?? requests.length - 1].done.complete(
        PcmAudio(fakeAudio('x' * 9).samples, unknownWords: unknownWords),
      );
  void fail(TtsException error) => requests.last.done.completeError(error);

  @override
  Future<PcmAudio> synthesize(
    String text, {
    required String voiceId,
    double speed = 1,
    String? jobId,
    TtsPriority priority = TtsPriority.render,
  }) {
    expect(priority, TtsPriority.preview);
    expect(cancelled, isNot(contains(jobId)), reason: 'mã đã huỷ bị dùng lại');
    final done = Completer<PcmAudio>();
    requests.add((text: text, voiceId: voiceId, jobId: jobId, done: done));
    return done.future;
  }

  @override
  void cancel(String jobId) => cancelled.add(jobId);

  @override
  Future<void> releaseRemoved() async {}

  @override
  void enterBackground() {}

  @override
  void enterForeground() {}

  @override
  Future<void> close() async {}
}

/// Mỗi câu phát đến khi test gọi [finish], hoặc bị dừng.
class _FakePlayer implements PcmPlayer {
  int played = 0;
  bool broken = false;
  bool disposed = false;
  Completer<void>? _playing;

  void finish() {
    _playing?.complete();
    _playing = null;
  }

  @override
  bool get isPlaying => _playing != null;

  @override
  Duration get position => Duration.zero;

  @override
  Future<void> play(PcmAudio audio) {
    if (disposed) throw const PcmPlayerClosedException();
    if (broken) throw Exception('hỏng');
    finish();
    played++;
    return (_playing = Completer()).future;
  }

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> dispose() async {
    disposed = true;
    finish();
  }
}

void main() {
  late _FakeEngine engine;
  late List<_FakePlayer> players;
  late AppDatabase db;
  late FakeUiPreferences preferences;

  _FakePlayer player() => players.last;

  setUp(() {
    engine = _FakeEngine();
    players = [];
    db = openTestDatabase();
    addTearDown(db.close);
    preferences = FakeUiPreferences(voicePackPostponed: true);
  });

  Future<void> open(
    WidgetTester tester, {
    VoicePack pack = VoicePack.standard,
    FakeVoicePackDownloads? downloads,
  }) async {
    await pumpApp(
      tester,
      preferences: preferences,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      downloads:
          downloads ?? FakeVoicePackDownloads(const VoicePackReady(), {pack}),
      overrides: [
        ttsEngineProvider.overrideWithValue(engine),
        // Giữ autoDispose như player thật: không ai theo dõi là bị huỷ.
        pcmPlayerProvider.overrideWith((ref) {
          final player = _FakePlayer();
          players.add(player);
          ref.onDispose(player.dispose);
          return player;
        }),
      ],
    );
    await tester.tap(find.text('Giọng đọc'));
    await settle(tester);
  }

  void useTallScreen(WidgetTester tester) =>
      setScreen(tester, const Size(390, 1600));

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  List<String> names(WidgetTester tester) => [
    for (final tile in tester.widgetList<VoiceTile>(find.byType(VoiceTile)))
      tile.voice.name,
  ];

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await settle(tester);
  }

  testWidgets('hiện hai nhóm Anh, Mỹ với tên, giới tính và số giọng thật', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    expect(find.text('Gói Chuẩn · 10 giọng · offline'), findsOneWidget);
    expect(find.text('ANH-ANH (UK)'), findsOneWidget);
    expect(find.text('ANH-MỸ (US)'), findsOneWidget);
    expect(find.text('YÊU THÍCH'), findsNothing);
    expect(names(tester), [
      'Emma', 'Isabella', 'George', 'Fable', //
      'Heart', 'Bella', 'Sarah', 'Michael', 'Fenrir', 'Puck',
    ]);
    final emma = find.widgetWithText(VoiceTile, 'Emma');
    Finder inEmma(String text) =>
        find.descendant(of: emma, matching: find.text(text));
    expect(inEmma('E'), findsOneWidget);
    expect(inEmma('Nữ · Anh-Anh'), findsOneWidget);
    expect(find.text('Nam · Anh-Mỹ'), findsNWidgets(3));
  });

  testWidgets('gói Nhẹ: tám giọng Mỹ, nữ trước nam', (tester) async {
    useTallScreen(tester);
    await open(tester, pack: VoicePack.light);
    expect(find.text('Gói Nhẹ · 8 giọng · offline'), findsOneWidget);
    expect(names(tester), [
      'Bella', 'Luna', 'Rosie', 'Kiki', 'Jasper', 'Bruno', 'Hugo', 'Leo', //
    ]);
    await press(tester, find.widgetWithText(FilterChip, 'Anh'));
    expect(names(tester), isEmpty);
    expect(find.text('Không có giọng nào khớp bộ lọc'), findsOneWidget);
    await press(tester, find.widgetWithText(FilterChip, 'Tất cả'));
    expect(names(tester), hasLength(8));
  });

  testWidgets('lọc theo vùng và giới tính, mở lại app vẫn nhớ', (tester) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.widgetWithText(FilterChip, 'Anh'));
    await press(tester, find.widgetWithText(FilterChip, 'Nam'));
    expect(names(tester), ['George', 'Fable']);

    await open(tester);
    expect(names(tester), ['George', 'Fable']);
    await press(tester, find.widgetWithText(FilterChip, 'Mỹ'));
    expect(names(tester), ['Michael', 'Fenrir', 'Puck']);
    await press(tester, find.widgetWithText(FilterChip, 'Mỹ'));
    expect(names(tester), hasLength(5));
    expect(preferences.voiceFilter.accent, isNull);
    expect(preferences.voiceFilter.gender, VoiceGender.male);
    await press(tester, find.widgetWithText(FilterChip, 'Tất cả'));
    expect(names(tester), hasLength(10));
  });

  testWidgets('nghe câu mẫu: tạo, phát, hết câu thì về nút nghe', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe George'));
    expect(engine.requests.single.text, _sample);
    expect(engine.requests.single.voiceId, 'bm_george');
    // Đang tạo: chưa phát, bấm được để dừng.
    expect(find.byTooltip('Dừng George'), findsOneWidget);
    expect(find.byIcon(Icons.stop), findsNothing);
    expect(player().isPlaying, isFalse);

    // Model thật mất vài giây; trình phát phải còn sống khi đọc xong.
    await tester.pump(const Duration(seconds: 5));
    engine.finish();
    await settle(tester);
    expect(players, hasLength(1));
    expect(player().isPlaying, isTrue);
    expect(find.byIcon(Icons.stop), findsOneWidget);

    player().finish();
    await settle(tester);
    expect(find.byTooltip('Nghe George'), findsOneWidget);
    expect(find.byIcon(Icons.stop), findsNothing);
  });

  testWidgets('câu có từ lạ: vẫn phát và báo từ cần nghe lại', (tester) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe Emma'));
    engine.finish(null, ['Zorblax', '你好']);
    await settle(tester);
    expect(player().isPlaying, isTrue);
    expect(find.text('Từ lạ, hãy nghe lại: Zorblax, 你好'), findsOneWidget);
  });

  testWidgets('Câu thử dài hơn 400 ký tự: báo quá dài, không gọi engine', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    await tester.enterText(find.byType(TextField), 'water ' * 80);
    await press(tester, find.byTooltip('Nghe Emma'));
    expect(engine.requests, isEmpty);
    expect(find.text('Câu quá dài, hãy tách thành nhiều câu'), findsOneWidget);
    expect(find.byTooltip('Nghe Emma'), findsOneWidget);
  });

  testWidgets('sửa Câu thử thì đọc câu mới, giờ và tiền được đổi thành chữ', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    expect(find.widgetWithText(TextField, _sample), findsOneWidget);
    const text = 'The 7:45 train costs £12.50.';
    await tester.enterText(find.byType(TextField), text);
    await press(tester, find.byTooltip('Nghe Emma'));
    expect(
      engine.requests.single.text,
      'The seven forty-five train costs twelve pounds fifty.',
    );
    // Ô nhập giữ nguyên chữ giáo viên gõ.
    expect(find.text(text), findsOneWidget);
  });

  testWidgets('đang phát mà bấm giọng khác thì dừng ngay giọng cũ', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe George'));
    engine.finish();
    await settle(tester);

    await press(tester, find.byTooltip('Nghe Emma'));
    expect(player().isPlaying, isFalse, reason: 'im ngay khi đang tạo câu mới');
    expect(find.byTooltip('Nghe George'), findsOneWidget);
    expect(find.byTooltip('Dừng Emma'), findsOneWidget);
    engine.finish();
    await settle(tester);
    expect(player().isPlaying, isTrue);
    expect(player().played, 2);
    expect(find.byTooltip('Dừng Emma'), findsOneWidget);
  });

  testWidgets('đang tạo mà bấm giọng khác: câu cũ xong muộn không phát', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe George'));
    await press(tester, find.byTooltip('Nghe Emma'));
    expect(engine.cancelled, {engine.requests.first.jobId});
    engine.finish(0);
    await settle(tester);
    expect(player().played, 0);
    expect(find.byTooltip('Dừng Emma'), findsOneWidget);
    engine.finish(1);
    await settle(tester);
    expect(player().played, 1);
    expect(player().isPlaying, isTrue);
  });

  testWidgets('bấm lại để dừng, lúc đang phát và lúc đang tạo', (tester) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe George'));
    engine.finish();
    await settle(tester);
    await press(tester, find.byTooltip('Dừng George'));
    expect(player().isPlaying, isFalse);
    expect(find.byTooltip('Nghe George'), findsOneWidget);

    await press(tester, find.byTooltip('Nghe George'));
    await press(tester, find.byTooltip('Dừng George'));
    // Lỗi do chính app huỷ thì không hiện cho giáo viên.
    engine.fail(const TtsCancelledException());
    await settle(tester);
    expect(player().played, 1);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byTooltip('Nghe George'), findsOneWidget);
  });

  testWidgets('sang tab khác thì dừng, quay lại vẫn nghe được', (tester) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe George'));
    engine.finish();
    await settle(tester);
    await tab(tester, 'Thư viện');
    expect(player().isPlaying, isFalse);

    await tab(tester, 'Giọng đọc');
    expect(find.byTooltip('Nghe George'), findsOneWidget);
    await press(tester, find.byTooltip('Nghe George'));
    await tab(tester, 'Cài đặt');
    engine.finish();
    await settle(tester);
    expect(players.map((p) => p.isPlaying), everyElement(isFalse));

    await tab(tester, 'Giọng đọc');
    await press(tester, find.byTooltip('Nghe George'));
    engine.finish();
    await settle(tester);
    expect(player().isPlaying, isTrue);
  });

  testWidgets('app vào nền thì dừng', (tester) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Nghe George'));
    engine.finish();
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(player().isPlaying, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.byTooltip('Nghe George'), findsOneWidget);
  });

  testWidgets('lỗi tạo hoặc phát: hiện thông báo, bấm lại được', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    for (final (error, message) in [
      (const TtsUnreadableWordsException(['9']), 'Chưa đọc được: 9'),
      (const TtsVoiceUnavailableException(), 'Chưa cài gói có giọng này'),
      (const TtsFailedException('x'), 'Không tạo được giọng đọc, thử lại'),
    ]) {
      await press(tester, find.byTooltip('Nghe Emma'));
      engine.fail(error);
      await settle(tester);
      expect(find.text(message), findsOneWidget);
      expect(find.byTooltip('Nghe Emma'), findsOneWidget);
    }
    player().broken = true;
    await press(tester, find.byTooltip('Nghe Emma'));
    engine.finish();
    await settle(tester);
    expect(find.text('Không phát được giọng đọc, thử lại'), findsOneWidget);
    expect(find.byTooltip('Nghe Emma'), findsOneWidget);
  });

  testWidgets('đánh dấu ★: lên nhóm Yêu thích, mở lại app vẫn còn', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(tester);
    await press(tester, find.byTooltip('Yêu thích George'));
    expect(find.text('YÊU THÍCH'), findsOneWidget);
    expect(names(tester).first, 'George');
    expect(names(tester), hasLength(10));

    await open(tester);
    expect(names(tester).first, 'George');
    // Bộ lọc áp dụng cho cả nhóm Yêu thích.
    await press(tester, find.widgetWithText(FilterChip, 'Mỹ'));
    expect(names(tester), isNot(contains('George')));
    await press(tester, find.widgetWithText(FilterChip, 'Tất cả'));

    await press(tester, find.byTooltip('Yêu thích George'));
    expect(find.text('YÊU THÍCH'), findsNothing);
    expect(names(tester).first, 'Emma');
  });

  testWidgets('chưa có gói: nút tải mở màn chọn gói, cài xong hiện danh sách', (
    tester,
  ) async {
    useTallScreen(tester);
    final downloads = FakeVoicePackDownloads();
    await open(tester, downloads: downloads);
    expect(find.text('Chưa có giọng đọc nào'), findsOneWidget);
    expect(find.byType(VoiceTile), findsNothing);
    await tester.tap(find.text('Tải giọng đọc'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn gói giọng đọc'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    downloads.change(const VoicePackDownloading(VoicePack.standard, 0.42));
    await settle(tester);
    expect(find.text('Đang tải giọng đọc 42%'), findsOneWidget);
    expect(find.text('Tải giọng đọc'), findsNothing);

    downloads.installed.add(VoicePack.standard);
    downloads.change(const VoicePackReady());
    await settle(tester);
    expect(find.text('Chưa có giọng đọc nào'), findsNothing);
    expect(names(tester), hasLength(10));
  });

  testWidgets('đang tải thêm gói khác vẫn dùng được gói đã cài', (
    tester,
  ) async {
    useTallScreen(tester);
    await open(
      tester,
      downloads: FakeVoicePackDownloads(
        const VoicePackDownloading(VoicePack.standard, 0.1),
        {VoicePack.light},
      ),
    );
    expect(names(tester), hasLength(8));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'màn hẹp 320 dp, chữ gấp đôi, nền ${brightness.name}: không tràn, đọc được',
      (tester) async {
        setScreen(tester, const Size(320, 640), textScale: 2);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        preferences.voiceFilter = const VoiceFilter(accent: Accent.uk);
        await open(tester);
        await press(tester, find.byTooltip('Nghe Isabella'));
        engine.finish();
        await settle(tester);
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      },
    );
  }

  testWidgets('có cả hai gói: danh sách theo gói mặc định, đổi gói khi đang '
      'nghe thì dừng', (tester) async {
    useTallScreen(tester);
    final downloads = FakeVoicePackDownloads(
      const VoicePackReady(),
      VoicePack.values.toSet(),
    );
    await open(tester, downloads: downloads);
    expect(find.textContaining('Gói Chuẩn'), findsOneWidget);
    await press(tester, find.byTooltip('Nghe Emma'));
    engine.finish();
    await settle(tester);
    expect(player().isPlaying, isTrue);

    await downloads.setDefault(VoicePack.light);
    await settle(tester);
    expect(player().isPlaying, isFalse);
    expect(find.textContaining('Gói Nhẹ'), findsOneWidget);
    expect(names(tester), isNot(contains('Emma')));
    expect(names(tester), contains('Jasper'));
  });

  testWidgets('gói bị xoá khi model đang tạo câu: huỷ câu, không phát', (
    tester,
  ) async {
    final downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.standard,
    });
    await open(tester, downloads: downloads);
    await press(tester, find.byTooltip('Nghe Emma'));
    await downloads.remove(VoicePack.standard);
    await settle(tester);
    expect(engine.cancelled, contains(engine.requests.single.jobId));
    engine.finish();
    await settle(tester);
    expect(players.any((player) => player.isPlaying), isFalse);
    expect(find.text('Chưa có giọng đọc nào'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}
