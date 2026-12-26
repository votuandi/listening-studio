import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/app/theme/app_dimensions.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/render/render_queue.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/app_settings_repository.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_audio_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/app_filter_chip.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../../support/fake_preview.dart';
import '../../support/fake_render.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  late ProjectRepository projects;
  late CharacterRepository characters;
  late SegmentRepository segments;
  late FakePreviewEngine engine;
  late List<FakePcmPlayer> players;
  late int id;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    projects = ProjectRepository(db);
    characters = CharacterRepository(db);
    segments = SegmentRepository(db);
    engine = FakePreviewEngine();
    players = [];
  });

  /// Hai người, ba lượt 15 từ: 6 giây mỗi lượt ở 1.0x.
  Future<void> addDialogue(WidgetTester tester, {bool rendered = false}) async {
    await runDb(tester, () async {
      final project = await projects.create(
        title: 'Hotel booking',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      id = project.id;
      final cast = [
        for (final (name, voice) in [
          ('Receptionist', 'bf_emma'),
          ('Guest', 'bm_george'),
        ])
          (await characters.create(
            projectId: id,
            name: name,
            voiceId: voice,
          )).id,
      ];
      for (final (speaker, first) in [(0, 'One'), (1, 'Two'), (0, 'Three')]) {
        await segments.create(
          projectId: id,
          characterId: cast[speaker],
          content: '$first ${'word ' * 13}end.',
        );
      }
      if (rendered) await saveFakeAudio(db, id);
    });
  }

  Future<void> addPassage(WidgetTester tester, String text) =>
      runDb(tester, () async {
        final project = await segments.createPassage(
          title: 'Farm',
          accent: ProjectAccent.uk,
          text: text,
        );
        id = project.id;
      });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 1400),
    double textScale = 1,
    Set<VoicePack> installed = const {VoicePack.standard},
    FakeRenderQueue? queue,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      downloads: installed.isEmpty
          ? FakeVoicePackDownloads()
          : FakeVoicePackDownloads(const VoicePackReady(), installed),
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        ...previewOverrides(engine, players),
        if (queue != null) renderQueueProvider.overrideWith(() => queue),
      ],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(id)),
    );
    await settle(tester);
  }

  final gear = find.byTooltip('Cài đặt bài nghe');
  final title = find.text('Cài đặt bài nghe');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await settle(tester);
    await tester.tap(finder.last);
    await settle(tester);
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tap(tester, gear);
    expect(title, findsOneWidget);
    await runDb(tester, () async {
      await db.customStatement('CREATE TEMP TABLE writes (id INTEGER)');
      await db.customStatement(
        'CREATE TEMP TRIGGER count_writes AFTER UPDATE OF settings_json ON '
        'main.projects BEGIN INSERT INTO writes VALUES (1); END',
      );
    });
  }

  /// Số lần ghi cài đặt của bài từ lúc mở bảng.
  Future<int> countWrites(WidgetTester tester) => runDb(
    tester,
    () async =>
        (await db.customSelect('SELECT COUNT(*) AS n FROM writes').getSingle())
            .read<int>('n'),
  );

  /// Thanh trượt đứng thứ [index]: tốc độ, nghỉ câu, nghỉ lượt, đầu cuối.
  Finder slider(int index) => find.byType(Slider).at(index);

  /// Kéo bằng ngón tay từ núm tới khi thấy đúng [value]. `Slider` bỏ qua vài
  /// điểm ảnh đầu nên không tính trước được chỗ dừng tay.
  Future<void> drag(WidgetTester tester, int index, double value) async {
    await tester.ensureVisible(slider(index));
    await settle(tester);
    double shown() => tester.widget<Slider>(slider(index)).value;
    final widget = tester.widget<Slider>(slider(index));
    final track = tester.getRect(slider(index)).deflate(AppSpacing.md);
    final gesture = await tester.startGesture(
      Offset(
        track.left +
            track.width * (shown() - widget.min) / (widget.max - widget.min),
        tester.getCenter(slider(index)).dy,
      ),
    );
    for (var step = 0; step < 400 && shown() != value; step++) {
      await gesture.moveBy(Offset(value > shown() ? 2 : -2, 0));
      await tester.pump(const Duration(milliseconds: 2));
    }
    await gesture.up();
    await tester.pump();
    expect(shown(), value);
  }

  Future<LessonTuning> saved(WidgetTester tester) => runDb(
    tester,
    () async => LessonTuning((await projects.findById(id))!.settings, {
      for (final c in await characters.getByProject(id)) c.id: c.speedOffset,
    }),
  );

  bool selected(WidgetTester tester, String preset) => tester
      .widget<AppFilterChip>(find.widgetWithText(AppFilterChip, preset))
      .selected;

  List<bool> staleTurns(WidgetTester tester) => [
    for (final bubble in tester.widgetList<DialogueBubble>(
      find.byType(DialogueBubble),
    ))
      bubble.isStale,
  ];

  testWidgets('kéo thanh trượt: số và thời lượng đổi ngay, mỗi lần kéo chỉ ghi '
      'một lần; đóng bảng ngay sau đó vẫn không mất', (tester) async {
    await addDialogue(tester);
    await open(tester);
    // 3 lượt 6 giây, nghỉ 2 lần 0,8 giây.
    expect(find.text('~0:19'), findsOneWidget);
    await openSheet(tester);
    expect(find.text('Thời lượng ước tính: 0:19'), findsOneWidget);
    await drag(tester, 0, 75);
    expect(find.text('0.75x'), findsWidgets);
    expect(find.text('Thời lượng ước tính: 0:25'), findsOneWidget);
    await drag(tester, 1, 1500);
    await drag(tester, 2, 5000);
    await drag(tester, 3, 2000);
    expect(find.text('1.5 s'), findsOneWidget);
    expect(find.text('Thời lượng ước tính: 0:38'), findsOneWidget);

    // Bấm ra ngoài bảng, không bấm nút nào.
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(title, findsNothing);
    expect(await countWrites(tester), 4);
    expect(
      (await saved(tester)).settings,
      const LessonSettings(
        speed: 75,
        sentencePauseMs: 1500,
        turnPauseMs: 5000,
        edgePauseMs: 2000,
      ),
    );
    expect(find.text('~0:38'), findsOneWidget);

    // Mở lại app vẫn còn.
    await open(tester);
    await tap(tester, gear);
    expect(find.text('0.75x'), findsWidgets);
    expect(find.text('Thời lượng ước tính: 0:38'), findsOneWidget);
  });

  testWidgets('ba mẫu đặt cả tốc độ và khoảng nghỉ; chỉnh tay thì bỏ chọn', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await openSheet(tester);
    for (final (label, preset) in [
      ('A2 chậm', LessonPreset.a2),
      ('B1 chuẩn', LessonPreset.b1),
      ('B2+ tự nhiên', LessonPreset.b2),
    ]) {
      expect(selected(tester, label), isFalse);
      await tap(tester, find.text(label));
      expect(selected(tester, label), isTrue);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(
        (await saved(tester)).settings,
        preset.applyTo(const LessonSettings()),
      );
    }
    await drag(tester, 3, 1000);
    expect(selected(tester, 'B2+ tự nhiên'), isTrue);
    await drag(tester, 2, 1000);
    expect(selected(tester, 'B2+ tự nhiên'), isFalse);
    await tap(tester, find.text('Áp dụng'));
  });

  testWidgets('tốc độ riêng của nhân vật: từng nấc 0.05, dừng ở ±0.15 và ở '
      '1.2; chỉ lượt của người đó cần tạo lại', (tester) async {
    await addDialogue(tester, rendered: true);
    await open(tester);
    expect(staleTurns(tester), [false, false, false]);
    await openSheet(tester);
    expect(find.text('Âm thanh đã tạo vẫn khớp'), findsOneWidget);
    expect(find.text('Tốc độ chung'), findsNWidgets(2));
    final faster = find.byTooltip('Cho Guest đọc nhanh lên');
    final slower = find.byTooltip('Cho Guest đọc chậm lại');
    bool enabled(Finder finder) =>
        tester
            .widget<IconButton>(
              find.ancestor(of: finder, matching: find.byType(IconButton)),
            )
            .onPressed !=
        null;
    for (var i = 0; i < 3; i++) {
      expect(enabled(slower), isTrue);
      await tap(tester, slower);
    }
    expect(enabled(slower), isFalse);
    expect(find.text('0.85x'), findsOneWidget);
    expect(find.text('Chậm hơn 0.15x'), findsOneWidget);
    expect(find.text('Tốc độ chung'), findsOneWidget);
    expect(find.text('Cần tạo lại âm thanh'), findsOneWidget);

    // Tốc độ chung đổi thì độ lệch đi theo.
    await drag(tester, 0, 115);
    expect(find.text('Chậm hơn 0.15x'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tap(tester, faster);
    }
    expect(find.text('Nhanh hơn 0.05x'), findsOneWidget);
    expect(enabled(faster), isFalse);
    await drag(tester, 0, 100);
    await tap(tester, find.text('Áp dụng'));
    expect(title, findsNothing);
    expect((await saved(tester)).speedOffsets.values, [0, 5]);
    expect(staleTurns(tester), [false, true, false]);
  });

  testWidgets('đổi khoảng nghỉ của bài đã tạo: báo chỉ cần ghép lại, không '
      'lượt nào cần tạo lại; đổi về thì hết', (tester) async {
    await addDialogue(tester, rendered: true);
    await open(tester);
    expect(find.text('Chỉ cần ghép lại'), findsNothing);
    await openSheet(tester);
    await drag(tester, 2, 3000);
    expect(find.text('Chỉ cần ghép lại, không phải đọc lại'), findsOneWidget);
    await tap(tester, find.text('Áp dụng'));
    expect(find.text('Chỉ cần ghép lại'), findsOneWidget);
    expect(staleTurns(tester), [false, false, false]);

    await tap(tester, find.byType(BackButton));
    expect(find.text('Chỉ cần ghép lại'), findsOneWidget);
    expect(find.text('Cần tạo lại'), findsNothing);

    await tap(tester, find.text('Hotel booking'));
    await tap(tester, gear);
    await drag(tester, 2, 800);
    expect(find.text('Âm thanh đã tạo vẫn khớp'), findsOneWidget);
    await tap(tester, find.text('Áp dụng'));
    expect(find.text('Chỉ cần ghép lại'), findsNothing);
  });

  testWidgets(
    'đã xoá hết gói giọng: đổi khoảng nghỉ vẫn bấm ghép lại được, đổi '
    'tốc độ thì đòi gói',
    (tester) async {
      await addDialogue(tester, rendered: true);
      final queue = FakeRenderQueue();
      await open(tester, installed: {}, queue: queue);
      await tap(tester, gear);
      await drag(tester, 0, 80);
      await tap(tester, find.text('Áp dụng'));
      await tap(tester, find.text('Tạo âm thanh'));
      expect(queue.calls, isEmpty);
      expect(find.text('Tải ngay'), findsWidgets);

      await tap(tester, gear);
      await drag(tester, 0, 100);
      await drag(tester, 2, 2000);
      await tap(tester, find.text('Áp dụng'));
      expect(find.text('Chỉ cần ghép lại'), findsOneWidget);
      await tap(tester, find.text('Tạo âm thanh'));
      expect(queue.calls, ['start']);
    },
  );

  testWidgets('bài chưa có âm thanh thì không nói gì về tạo lại', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await openSheet(tester);
    await drag(tester, 0, 80);
    expect(find.text('Cần tạo lại âm thanh'), findsNothing);
    await tap(tester, find.text('Áp dụng'));
    expect(staleTurns(tester), [false, false, false]);
  });

  testWidgets('đặt làm mặc định: nút đổi thành đã đặt, bài mới dùng nhịp này, '
      'bài khác không đổi', (tester) async {
    await addDialogue(tester);
    final old = id;
    await addPassage(tester, 'One. Two.\n\nThree.');
    await open(tester);
    await openSheet(tester);
    expect(find.text('Tốc độ riêng từng nhân vật'), findsNothing);
    expect(find.text('Nghỉ giữa các đoạn'), findsOneWidget);
    expect(find.text('Đang là mặc định cho bài mới'), findsOneWidget);
    await tap(tester, find.text('A2 chậm'));
    await tap(tester, find.text('Đặt làm mặc định cho bài mới'));
    expect(find.text('Đang là mặc định cho bài mới'), findsOneWidget);
    expect(
      tester
          .widget<AppButton>(
            find.widgetWithText(AppButton, 'Đang là mặc định cho bài mới'),
          )
          .onPressed,
      isNull,
    );
    await tap(tester, find.text('Áp dụng'));
    final a2 = LessonPreset.a2.applyTo(const LessonSettings());
    expect(
      await runDb(tester, AppSettingsRepository(db).readLessonDefaults),
      a2,
    );
    final created = await runDb(
      tester,
      () => projects.create(
        title: 'New',
        type: ProjectType.passage,
        accent: ProjectAccent.uk,
      ),
    );
    expect(created.settings, a2);
    await settle(tester);
    final other = await runDb(tester, () => projects.findById(old));
    expect(other!.settings, const LessonSettings());
  });

  testWidgets('câu dính nhau: màn soạn, bảng cài đặt và Thư viện cùng số từ, '
      'cùng thời lượng', (tester) async {
    // Tách câu làm "back.How" thành hai từ, đếm trên bản gốc là một.
    const glued = 'Welcome back.How are you?Fine.';
    await addPassage(tester, '$glued\n\n...\n\n$glued');
    await open(tester);
    String shown() => tester
        .widgetList<Text>(find.textContaining(RegExp(r'^~\d+:\d\d$')))
        .single
        .data!
        .substring(1);
    final duration = shown();
    expect(find.text('9 từ'), findsOneWidget);
    await tap(tester, gear);
    expect(find.text('Thời lượng ước tính: $duration'), findsOneWidget);
    await tap(tester, find.text('Áp dụng'));
    expect(shown(), duration);
    await tap(tester, find.byType(BackButton));
    expect(find.textContaining('~$duration'), findsOneWidget);
    expect(find.textContaining('9 từ'), findsOneWidget);
  });

  testWidgets('không ghi được thì báo trong bảng, sửa được thì tự lưu', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await openSheet(tester);
    await runDb(
      tester,
      () => db.customStatement(
        'CREATE TEMP TRIGGER block BEFORE UPDATE OF settings_json ON '
        "main.projects BEGIN SELECT RAISE(ABORT, 'blocked'); END",
      ),
    );
    await drag(tester, 0, 80);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('Chưa lưu được cài đặt bài nghe'), findsOneWidget);
    await runDb(tester, () => db.customStatement('DROP TRIGGER block'));
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(find.text('Chưa lưu được cài đặt bài nghe'), findsNothing);
    expect((await saved(tester)).settings.speed, 80);
  });

  testWidgets('app rời màn hình lúc bảng còn mở thì lưu ngay', (tester) async {
    await addDialogue(tester);
    await open(tester);
    await openSheet(tester);
    await drag(tester, 0, 80);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    expect((await saved(tester)).settings.speed, 80);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('nghe thử lượt và giọng dùng tốc độ của nhân vật', (
    tester,
  ) async {
    await addDialogue(tester);
    await runDb(tester, () async {
      final cast = await characters.getByProject(id);
      await projects.saveTuning(
        id,
        LessonTuning(const LessonSettings(speed: 90), {cast[1].id: -10}),
      );
    });
    await open(tester);
    await tap(tester, find.byTooltip('Nhân vật và giọng'));
    await tap(tester, find.byTooltip('Nghe Emma'));
    await tap(tester, find.byTooltip('Nghe George'));
    expect(engine.speeds, [0.9, 0.8]);
  });

  testWidgets('màn 320 dp, chữ gấp đôi: không tràn, vẫn chỉnh được', (
    tester,
  ) async {
    await addDialogue(tester, rendered: true);
    await open(tester, size: const Size(320, 640), textScale: 2);
    await tap(tester, gear);
    expect(tester.takeException(), isNull);
    await tap(tester, find.byTooltip('Cho Receptionist đọc nhanh lên'));
    expect(find.text('Nhanh hơn 0.05x'), findsOneWidget);
    await tap(tester, find.text('Áp dụng'));
    expect(tester.takeException(), isNull);
    expect((await saved(tester)).speedOffsets.values, [5, 0]);
  });

  testWidgets('trình đọc màn hình: thanh trượt có tên và giá trị, nút có nhãn, '
      'vùng chạm đủ lớn', (tester) async {
    final semantics = tester.ensureSemantics();
    await addDialogue(tester);
    await open(tester);
    await openSheet(tester);
    for (final (index, label, value) in [
      (0, 'Tốc độ đọc', '1.00x'),
      (1, 'Nghỉ giữa các câu', '0.4 giây'),
      (2, 'Nghỉ giữa các lượt', '0.8 giây'),
      (3, 'Nghỉ đầu và cuối bài', '0.0 giây'),
    ]) {
      final data = tester.getSemantics(slider(index)).getSemanticsData();
      expect((data.label, data.value), (label, value));
      expect(data.hasAction(SemanticsAction.increase), isTrue);
    }
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('cách đọc tag: lưu theo bài, bài đã tạo chỉ lượt có tag phải tạo '
      'lại, đổi về thì là mới', (tester) async {
    await addDialogue(tester);
    await runDb(tester, () async {
      final turn = (await segments.getByProject(id)).last;
      await segments.setContent(turn.id, 'I am {spell:WALLACE}.');
      final audios = ProjectAudioRepository(db);
      final script = (await audios.readScript(id, VoicePack.standard))!;
      await audios.save(script, directory: 'a', duration: Duration.zero);
    });
    await open(tester);
    expect(staleTurns(tester), [false, false, false]);
    await openSheet(tester);
    Finder option(String title) => find.widgetWithText(SwitchListTile, title);
    bool isOn(String title) =>
        tester.widget<SwitchListTile>(option(title)).value;
    const letters = 'Gộp chữ cái lặp khi đánh vần';
    const digits = 'Gộp chữ số lặp khi đọc số';
    const zero = 'Đọc số 0 là “oh”';
    expect([isOn(letters), isOn(digits), isOn(zero)], [true, false, true]);

    await tap(tester, option(zero));
    expect(find.text('077 đọc là zero, double seven'), findsOneWidget);
    expect(find.textContaining('không đọc lại'), findsNothing);
    await tap(tester, option(letters));
    await tap(tester, find.text('Áp dụng'));
    expect(
      (await saved(tester)).settings.tags,
      const TagOptions(doubleLetters: false, zeroAsOh: false),
    );
    expect(staleTurns(tester), [false, false, true]);

    // Nghe thử dùng đúng cách đọc vừa chọn.
    await tap(tester, find.byTooltip('Nghe lượt 3'));
    for (var i = 0; i < 4; i++) {
      engine.finish();
      await settle(tester);
    }
    expect(
      engine.requests.map((r) => r.text),
      containsAllInOrder(['I am', 'W.', 'A.', 'L.']),
    );

    await tap(tester, gear);
    await tap(tester, option(letters));
    await tap(tester, find.text('Áp dụng'));
    expect(staleTurns(tester), [false, false, false]);
  });
}
