import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/favorite_voice_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/voices/voice_tile.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_preview.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _sample = "Hello, I'm Emma. Welcome to today's listening lesson.";

void main() {
  late AppDatabase db;
  late ProjectRepository projects;
  late CharacterRepository characters;
  late SegmentRepository segments;
  late FakePreviewEngine engine;
  late List<FakePcmPlayer> players;
  late FakeVoicePackDownloads downloads;
  late int projectId;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    projects = ProjectRepository(db);
    characters = CharacterRepository(db);
    segments = SegmentRepository(db);
    engine = FakePreviewEngine();
    players = [];
    downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.standard,
    });
  });

  /// Hội thoại ở khách sạn; [voices] là giọng đã gán từ trước, theo thứ tự.
  Future<void> addDialogue(
    WidgetTester tester, {
    List<String> names = const ['Receptionist', 'Guest', 'Manager'],
    List<String?> voices = const [],
    List<(int, String)> lines = const [
      (0, 'Good morning. How can I help you?'),
      (1, "I'd like to book a room for two nights. Is that possible?"),
      (2, 'Of course.'),
      (1, 'Great.'),
    ],
    ProjectAccent accent = ProjectAccent.uk,
  }) => runDb(tester, () async {
    final project = await projects.create(
      title: 'Hotel booking',
      type: ProjectType.dialogue,
      accent: accent,
    );
    projectId = project.id;
    final cast = [
      for (final (i, name) in names.indexed)
        await characters.create(
          projectId: projectId,
          name: name,
          voiceId: voices.elementAtOrNull(i),
        ),
    ];
    for (final (speaker, text) in lines) {
      await segments.create(
        projectId: projectId,
        characterId: cast[speaker].id,
        content: text,
      );
    }
  });

  Future<void> addPassage(WidgetTester tester, [String text = '']) =>
      runDb(tester, () async {
        final project = await segments.createPassage(
          title: 'Farm',
          accent: ProjectAccent.us,
          text: text,
        );
        projectId = project.id;
      });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 2000),
    double textScale = 1,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      downloads: downloads,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: previewOverrides(engine, players),
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(projectId)),
    );
    await settle(tester);
  }

  /// Bảng chọn giọng nằm trên bảng gán giọng nên lấy kết quả sau cùng.
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await settle(tester);
    await tester.tap(finder.last);
    await settle(tester);
  }

  final openButton = find.byTooltip('Nhân vật và giọng');
  Finder change(String name) => find.byTooltip('Đổi giọng của $name');
  Finder tile(String voice) => find.widgetWithText(VoiceTile, voice);
  Finder play(String voice) => find.byTooltip('Nghe $voice');
  final picker = find.textContaining('Chọn giọng cho');

  /// Giọng ghi trên nút của [name] trong bảng gán giọng.
  String shown(WidgetTester tester, String name) => tester
      .widget<Text>(
        find.descendant(of: change(name), matching: find.byType(Text)).first,
      )
      .data!;

  List<String> tiles(WidgetTester tester) => [
    for (final tile in tester.widgetList<VoiceTile>(find.byType(VoiceTile)))
      tile.voice.name,
  ];

  Future<List<String?>> assigned(WidgetTester tester) => runDb(
    tester,
    () async => [
      for (final c in await characters.getByProject(projectId)) c.voiceId,
    ],
  );

  ProjectAccent accent(WidgetTester tester) => tester
      .widget<SegmentedButton<ProjectAccent>>(
        find.byType(SegmentedButton<ProjectAccent>),
      )
      .selected
      .single;

  Finder segment(String label) => find.descendant(
    of: find.byType(SegmentedButton<ProjectAccent>),
    matching: find.text(label),
  );

  /// Chữ của các lượt có dấu "Cần tạo lại".
  List<String> stale(WidgetTester tester) => [
    for (final bubble in tester.widgetList<DialogueBubble>(
      find.byType(DialogueBubble),
    ))
      if (bubble.isStale) bubble.text,
  ];

  FakePcmPlayer player() => players.last;

  testWidgets('hành trình: gán sẵn, nghe thử, đổi một giọng, đổi vùng cả bài, '
      'mở lại app vẫn còn', (tester) async {
    await addDialogue(tester);
    await open(tester);
    expect(await assigned(tester), ['bf_emma', 'bm_george', 'bf_isabella']);
    expect(stale(tester), isEmpty);
    await runDb(tester, () => saveFakeAudio(db, projectId));

    await tap(tester, openButton);
    expect(find.text('Hotel booking · 3 nhân vật'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    expect(accent(tester), ProjectAccent.uk);
    expect(
      [
        for (final name in ['Receptionist', 'Guest', 'Manager'])
          shown(tester, name),
      ],
      ['Emma', 'George', 'Isabella'],
    );
    expect(find.text('Nữ · Anh-Anh'), findsNWidgets(2));
    expect(find.text('Nam · Anh-Anh'), findsOneWidget);

    // Chạm vào dòng, không cần trúng nút.
    await tap(tester, find.text('Guest'));
    expect(find.text('Chọn giọng cho Guest'), findsOneWidget);
    expect(find.text('Nghe thử bằng câu đầu tiên của Guest'), findsOneWidget);
    expect(tiles(tester), [
      'George', 'Fable', 'Michael', 'Fenrir', 'Puck', //
      'Emma', 'Isabella', 'Heart', 'Bella', 'Sarah',
    ]);
    expect(find.text('NAM · ANH-ANH'), findsOneWidget);
    expect(
      find.descendant(of: tile('George'), matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    await tap(tester, play('Fable'));
    expect(engine.requests.single.voiceId, 'bm_fable');
    expect(
      engine.requests.single.text,
      "I'd like to book a room for two nights.",
    );
    engine.finish();
    await settle(tester);
    expect(player().isPlaying, isTrue);

    await tap(tester, tile('Fable'));
    await tap(tester, find.widgetWithText(AppButton, 'Chọn Fable'));
    expect(picker, findsNothing);
    expect(players.any((player) => player.isPlaying), isFalse);
    expect(shown(tester, 'Guest'), 'Fable');
    // Dấu ở Guest trong bảng và ở hai lượt của Guest phía dưới.
    expect(find.text('Cần tạo lại'), findsNWidgets(3));
    expect(await assigned(tester), ['bf_emma', 'bm_fable', 'bf_isabella']);
    expect(stale(tester), [
      "I'd like to book a room for two nights. Is that possible?",
      'Great.',
    ]);

    await tap(tester, segment('Mỹ'));
    expect(accent(tester), ProjectAccent.us);
    expect(await assigned(tester), ['af_heart', 'am_fenrir', 'af_bella']);
    expect(find.text('Nữ · Anh-Mỹ'), findsNWidgets(2));
    expect(find.text('Nam · Anh-Mỹ'), findsOneWidget);
    await tap(tester, find.text('Xong'));
    expect(openButton, findsOneWidget);
    expect(find.text('Cần tạo lại'), findsNWidgets(4));

    await open(tester);
    expect(find.text('Cần tạo lại'), findsNWidgets(4));
    await tap(tester, openButton);
    expect(accent(tester), ProjectAccent.us);
    expect(shown(tester, 'Guest'), 'Fenrir');
  });

  testWidgets('bài chưa từng tạo: đổi giọng cũng không báo cần tạo lại', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, segment('Mỹ'));
    expect(await assigned(tester), ['af_heart', 'am_michael', 'af_bella']);
    await tap(tester, find.text('Xong'));
    expect(find.text('Cần tạo lại'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('Chưa tạo audio'), findsOneWidget);
  });

  testWidgets('giọng người khác đang dùng: ghi rõ của ai, nghe được nhưng '
      'không chọn được', (tester) async {
    await addDialogue(tester);
    await open(tester);
    await runDb(tester, () => saveFakeAudio(db, projectId));
    await tap(tester, openButton);
    await tap(tester, change('Guest'));
    expect(find.text('Đang dùng cho Receptionist'), findsOneWidget);
    expect(find.text('Đang dùng cho Manager'), findsOneWidget);
    await tap(tester, tile('Emma'));
    expect(find.widgetWithText(AppButton, 'Chọn George'), findsOneWidget);
    await tap(tester, play('Emma'));
    expect(engine.requests.single.voiceId, 'bf_emma');

    // Giữ nguyên giọng thì không có gì phải tạo lại.
    await tap(tester, find.widgetWithText(AppButton, 'Chọn George'));
    expect(find.text('Cần tạo lại'), findsNothing);
    expect(stale(tester), isEmpty);
  });

  testWidgets('giọng yêu thích đứng đầu bảng chọn, kể cả khác giới; lọc được', (
    tester,
  ) async {
    await addDialogue(tester);
    await runDb(tester, () => FavoriteVoiceRepository(db).add('af_sarah'));
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, change('Guest'));
    expect(find.text('YÊU THÍCH'), findsOneWidget);
    expect(tiles(tester).take(2), ['Sarah', 'George']);
    await tap(tester, find.byTooltip('Yêu thích Puck'));
    expect(tiles(tester).take(3), ['Puck', 'Sarah', 'George']);

    await tap(tester, find.widgetWithText(FilterChip, 'Nam'));
    await tap(tester, find.widgetWithText(FilterChip, 'Mỹ'));
    expect(tiles(tester), ['Puck', 'Michael', 'Fenrir']);
  });

  testWidgets('chưa có lời thoại: nghe thử bằng câu mẫu', (tester) async {
    await addDialogue(tester, lines: const [(0, '...'), (0, 'Hi there. Bye.')]);
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, play('Emma'));
    expect(engine.requests.last.text, 'Hi there.');
    await tap(tester, play('George'));
    expect(engine.requests.last.text, _sample);
    await tap(tester, change('Guest'));
    expect(
      find.text('Chưa có lời để đọc, nghe thử bằng câu mẫu'),
      findsOneWidget,
    );
  });

  testWidgets('đoạn văn: một người đọc, đổi giọng thì thẻ và Thư viện báo cần '
      'tạo lại', (tester) async {
    await addPassage(tester, '\n\nMy name is Tom. I live near York.');
    await runDb(tester, () => saveFakeAudio(db, projectId));
    await open(tester);
    expect(find.text('Người đọc: Heart'), findsOneWidget);
    expect(find.text('Nữ · Anh-Mỹ'), findsOneWidget);
    await tap(tester, find.text('Người đọc: Heart'));
    expect(segment('Mỹ'), findsOneWidget);
    expect(segment('Trộn'), findsNothing);
    await tap(tester, change('Người đọc'));
    expect(find.text('Nghe thử bằng câu đầu tiên của bài'), findsOneWidget);
    await tap(tester, play('Puck'));
    expect(engine.requests.single.text, 'My name is Tom.');
    await tap(tester, tile('Puck'));
    await tap(tester, find.widgetWithText(AppButton, 'Chọn Puck'));
    await tap(tester, segment('Anh'));
    expect(shown(tester, 'Người đọc'), isNot('Puck'));
    await tap(tester, find.text('Xong'));
    expect(find.text('Cần tạo lại'), findsOneWidget);
    final project = await runDb(tester, () => projects.findById(projectId));
    expect(findTtsVoice(project!.voiceId!)!.gender, VoiceGender.male);
    expect(findTtsVoice(project.voiceId!)!.accent, Accent.uk);

    // Đổi tiêu đề sau đó không trả lại vùng giọng cũ.
    await tester.enterText(find.byType(EditableText).first, 'My farm');
    await settle(tester);
    final renamed = await runDb(tester, () => projects.findById(projectId));
    expect((renamed!.title, renamed.accent), ('My farm', ProjectAccent.uk));
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('Cần tạo lại'), findsOneWidget);
    expect(find.text('Chưa tạo audio'), findsNothing);
  });

  testWidgets('đoạn văn vừa gõ chưa kịp lưu: nghe thử đúng chữ vừa gõ', (
    tester,
  ) async {
    await addPassage(tester);
    await open(tester);
    await tester.enterText(find.byType(EditableText).last, 'Just typed. Two.');
    await tester.pump();
    await tap(tester, find.text('Người đọc: Heart'));
    await tap(tester, play('Heart'));
    expect(engine.requests.single.text, 'Just typed.');
  });

  testWidgets('thêm nhân vật: có giọng ngay, khác mọi giọng đang dùng', (
    tester,
  ) async {
    await addDialogue(tester, voices: ['bf_emma', 'bm_george', 'bm_fable']);
    await open(tester);
    await tap(tester, find.byTooltip('Thêm nhân vật'));
    expect(await assigned(tester), [
      'bf_emma', 'bm_george', 'bm_fable', 'bf_isabella', //
    ]);
    expect(stale(tester), isEmpty);
  });

  testWidgets('chưa có gói nào: vẫn thấy giọng đã gán, chưa nghe hay chọn '
      'được; cài xong dùng được ngay', (tester) async {
    downloads = FakeVoicePackDownloads();
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    expect(shown(tester, 'Guest'), 'George');
    expect(find.text('Chưa có giọng đọc'), findsOneWidget);
    await tester.tap(play('George'));
    await tester.tap(change('Guest'));
    await settle(tester);
    expect(engine.requests, isEmpty);
    expect(picker, findsNothing);

    downloads.installed.add(VoicePack.standard);
    downloads.change(const VoicePackReady());
    await settle(tester);
    expect(find.text('Chưa có giọng đọc'), findsNothing);
    await tap(tester, change('Guest'));
    expect(picker, findsOneWidget);
  });

  testWidgets('đổi gói mặc định khi đang mở bảng: hiện giọng đang dùng và '
      'giọng đã gán, không ghi đè, dừng tiếng', (tester) async {
    downloads.installed.add(VoicePack.light);
    await downloads.setDefault(VoicePack.standard);
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, change('Guest'));
    await tap(tester, tile('Fable'));
    await tap(tester, play('Fable'));
    engine.finish();
    await settle(tester);
    expect(player().isPlaying, isTrue);

    await downloads.setDefault(VoicePack.light);
    await settle(tester);
    expect(players.any((player) => player.isPlaying), isFalse);
    // Fable không còn trong danh sách nên trở về giọng đang đọc.
    expect(tiles(tester), hasLength(8));
    await tap(tester, find.widgetWithText(AppButton, 'Chọn Jasper'));
    expect(shown(tester, 'Guest'), 'Jasper');
    expect(find.text('Đã gán George (gói Chuẩn)'), findsOneWidget);
    expect(find.text('Gói Nhẹ chỉ có giọng Mỹ.'), findsOneWidget);
    await tester.tap(segment('Trộn'));
    await settle(tester);
    expect(await assigned(tester), ['bf_emma', 'bm_george', 'bf_isabella']);
    expect(find.text('Đã đổi giọng'), findsNothing);

    await downloads.setDefault(VoicePack.standard);
    await settle(tester);
    expect(shown(tester, 'Guest'), 'George');
    expect(find.textContaining('Đã gán'), findsNothing);
  });

  testWidgets('xoá gói đang dùng khi đang chọn giọng: huỷ câu, báo chưa có '
      'giọng', (tester) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, change('Guest'));
    await tap(tester, play('Fable'));
    await downloads.remove(VoicePack.standard);
    await settle(tester);
    expect(engine.cancelled, contains(engine.requests.single.jobId));
    expect(find.byType(VoiceTile), findsNothing);
    expect(find.textContaining('sau khi bạn tải gói giọng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bấm nhanh nhiều giọng: chỉ giọng cuối phát', (tester) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    for (final voice in ['Emma', 'George', 'Isabella']) {
      await tester.tap(play(voice));
      await tester.pump();
    }
    await settle(tester);
    for (var i = 0; i < engine.requests.length; i++) {
      engine.finish(i);
      await settle(tester);
    }
    expect(player().played, 1);
    expect(find.byTooltip('Dừng Isabella'), findsOneWidget);
    expect(find.byIcon(Icons.stop), findsOneWidget);
  });

  testWidgets('đang nghe thử mà đóng bảng hoặc tắt màn hình: dừng tiếng', (
    tester,
  ) async {
    await addDialogue(tester);
    setScreen(tester, const Size(390, 2000));
    await pumpApp(
      tester,
      downloads: downloads,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: previewOverrides(engine, players),
    );
    // Tab Giọng đọc đã mở thì vẫn sống ở dưới và giữ trình nghe thử.
    await tester.tap(find.text('Giọng đọc'));
    await settle(tester);
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(projectId)),
    );
    await settle(tester);
    bool isPlaying() => players.any((player) => player.isPlaying);
    Future<void> start() async {
      await tap(tester, play('Emma'));
      engine.finish();
      await settle(tester);
      expect(isPlaying(), isTrue);
    }

    await tap(tester, openButton);
    await start();
    await tap(tester, find.text('Xong'));
    expect(isPlaying(), isFalse);

    await tap(tester, openButton);
    await start();
    // Chạm ra ngoài bảng.
    await tester.tapAt(const Offset(195, 10));
    await settle(tester);
    expect(isPlaying(), isFalse);

    await tap(tester, openButton);
    await start();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(isPlaying(), isFalse);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  });

  testWidgets('nhân vật bị xoá khi đang chọn giọng cho họ: không ghi gì, '
      'không sập', (tester) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, change('Guest'));
    final guest = (await runDb(
      tester,
      () => characters.getByProject(projectId),
    ))[1];
    await tap(tester, tile('Fable'));
    await runDb(tester, () => characters.delete(guest.id, deleteTurns: true));
    await settle(tester);
    expect(find.byType(VoiceTile), findsNothing);
    await tester.tap(find.byTooltip('Đóng').last);
    await settle(tester);
    expect(change('Guest'), findsNothing);
    expect(await assigned(tester), ['bf_emma', 'bf_isabella']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('không đủ giọng của vùng: giữ giọng cũ và nói vì sao', (
    tester,
  ) async {
    await addDialogue(
      tester,
      accent: ProjectAccent.us,
      voices: ['af_heart', 'af_bella', 'af_sarah'],
    );
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, segment('Anh'));
    expect(await assigned(tester), ['bf_emma', 'bf_isabella', 'af_sarah']);
    expect(find.textContaining('không đủ giọng Anh-Anh'), findsOneWidget);
    await tap(tester, segment('Trộn'));
    expect(accent(tester), ProjectAccent.mixed);
    expect(find.textContaining('không đủ giọng'), findsNothing);
  });

  testWidgets('không ghi được, không đọc được, từ lạ: báo ngay trong bảng', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, openButton);
    await tap(tester, play('Emma'));
    engine.finish(null, ['Zorblax']);
    await settle(tester);
    expect(find.text('Từ lạ, hãy nghe lại: Zorblax'), findsOneWidget);
    await runDb(
      tester,
      () => db.customStatement(
        'CREATE TRIGGER full BEFORE UPDATE ON characters '
        "BEGIN SELECT RAISE(ABORT, 'x'); END",
      ),
    );
    await tap(tester, segment('Mỹ'));
    expect(find.text('Chưa lưu được thay đổi, hãy thử lại'), findsOneWidget);
    // Hỏng giữa chừng thì vùng giọng cũng không đổi.
    expect(accent(tester), ProjectAccent.uk);
    expect(stale(tester), isEmpty);

    await tap(tester, change('Guest'));
    await tap(tester, play('Fable'));
    engine.finish();
    await settle(tester);
    player().finish();
    await settle(tester);
    player().broken = true;
    await tap(tester, play('Fable'));
    engine.finish();
    await settle(tester);
    expect(find.text('Không phát được giọng đọc, thử lại'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn hẹp 320 dp, chữ gấp đôi, nền ${brightness.name}: không '
        'tràn, đọc được', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      downloads.installed.add(VoicePack.light);
      await downloads.setDefault(VoicePack.light);
      await addDialogue(
        tester,
        names: ['Receptionist at the front desk', 'Guest'],
        voices: ['bf_emma', 'bm_george'],
        lines: const [(0, 'Hello.')],
      );
      await open(tester, size: const Size(320, 640), textScale: 2);
      // Nút bị mép vùng cuộn cắt ngang trông như vùng chạm thấp, nên vùng chạm
      // của hai bảng được kiểm ở màn cao.
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await tap(tester, openButton);
      await check();
      await tap(tester, change('Receptionist at the front desk'));
      await check();
      await tap(tester, tile('Kiki'));
      await tap(tester, find.widgetWithText(AppButton, 'Chọn Kiki'));
      await check();
      await tap(tester, find.text('Xong'));
      expect(find.byType(DialogueBubble), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('đoạn văn trên màn hẹp, chữ gấp đôi: thẻ người đọc không tràn', (
    tester,
  ) async {
    await addPassage(tester, 'One.');
    await open(tester, size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
