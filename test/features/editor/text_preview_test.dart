import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/editor/dialogue_composer.dart';
import 'package:listening_studio/features/editor/project_voices.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_preview.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _lines = [
  'Good morning.',
  "I'd like a room for 2 nights. Is it possible? Thank you!",
  'Of course.',
];

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late FakePreviewEngine engine;
  late FakeAudioCache cache;
  late List<FakePcmPlayer> players;
  late FakeVoicePackDownloads downloads;
  late List<Character> cast;
  late int projectId;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    segments = SegmentRepository(db);
    engine = FakePreviewEngine();
    cache = FakeAudioCache();
    players = [];
    downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.standard,
    });
  });

  /// Receptionist đọc bằng Emma, Guest bằng George.
  Future<void> addDialogue(
    WidgetTester tester, [
    List<String> lines = _lines,
  ]) => runDb(tester, () async {
    final project = await ProjectRepository(db).create(
      title: 'Hotel',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    projectId = project.id;
    cast = [
      for (final (name, voice) in [
        ('Receptionist', 'bf_emma'),
        ('Guest', 'bm_george'),
      ])
        await CharacterRepository(db)
            .create(projectId: projectId, name: name, voiceId: voice),
    ];
    for (final (i, line) in lines.indexed) {
      await segments.create(
        projectId: projectId,
        characterId: cast[i % 2].id,
        content: line,
      );
    }
  });

  void openEditor(WidgetTester tester) => unawaited(
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .push<void>(AppRoutes.editor(projectId)),
  );

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 1200),
    double textScale = 1,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      downloads: downloads,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: previewOverrides(engine, players, cache: cache),
    );
    openEditor(tester);
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Finder play(int turn) => find.byTooltip('Nghe lượt $turn');
  Finder stop(int turn) => find.byTooltip('Dừng lượt $turn');
  Finder inButton(Finder button, Finder what) =>
      find.descendant(of: button, matching: what);
  bool isPlaying() => players.any((player) => player.isPlaying);
  int played() => players.fold(0, (sum, player) => sum + player.played);
  List<String> texts() => [for (final r in engine.requests) r.text];

  /// Số thứ tự các lượt đang có viền sáng.
  List<int> lit(WidgetTester tester) => [
    for (final bubble in tester.widgetList<DialogueBubble>(
      find.byType(DialogueBubble),
    ))
      if (bubble.isPlaying) bubble.number,
  ];

  /// Model đọc xong câu gần nhất.
  Future<void> finish(WidgetTester tester, [int? index]) async {
    engine.finish(index);
    await settle(tester);
  }

  Future<void> heardAll(WidgetTester tester) async {
    players.last.finish();
    await settle(tester);
  }

  testWidgets(
    'giữ mọi câu của lượt trong cache cho tới khi nghe xong hoặc dừng',
    (tester) async {
      await addDialogue(tester, ['One. Two.', 'Three.']);
      await open(tester);
      await tap(tester, play(1));
      expect(cache.held, hasLength(2));
      await finish(tester);
      expect(cache.held, hasLength(2));
      await tap(tester, stop(1));
      // Câu đầu đang phát bị dừng ngay.
      expect(cache.held, isEmpty);

      await tap(tester, play(2));
      expect(cache.held, hasLength(1));
      await finish(tester);
      await heardAll(tester);
      expect(cache.held, isEmpty);
    },
  );

  testWidgets(
    'nghe một lượt: vòng xoay, viền sáng khi phát, lần sau phát ngay',
    (tester) async {
      await addDialogue(tester);
      await open(tester);
      await tap(tester, play(1));
      expect(texts(), ['Good morning.']);
      expect(engine.requests.single.voiceId, 'bf_emma');
      expect(
        inButton(stop(1), find.byType(CircularProgressIndicator)),
        findsOneWidget,
      );
      expect(lit(tester), isEmpty);
      expect(isPlaying(), isFalse);

      await finish(tester);
      expect(isPlaying(), isTrue);
      expect(inButton(stop(1), find.byIcon(Icons.stop)), findsOneWidget);
      expect(lit(tester), [1]);

      await heardAll(tester);
      expect(play(1), findsOneWidget);
      expect(lit(tester), isEmpty);

      await tap(tester, play(1));
      expect(isPlaying(), isTrue);
      expect(texts(), hasLength(1), reason: 'câu đã có trong cache');
      await tap(tester, stop(1));
      expect(isPlaying(), isFalse);
    },
  );

  testWidgets('lượt nhiều câu: đọc trọn, đúng thứ tự, không lặp', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(2));
    expect(texts(), ["I'd like a room for two nights."]);
    expect(engine.requests.single.voiceId, 'bm_george');
    // Bong bóng giữ chữ giáo viên gõ.
    expect(find.text(_lines[1]), findsOneWidget);

    // Đang phát câu 1 thì câu 2 đã được tạo.
    await finish(tester);
    expect(played(), 1);
    expect(texts().skip(1), ['Is it possible?']);
    // Hết câu 1 mà câu 2 chưa xong thì lại có vòng xoay.
    await heardAll(tester);
    expect(
      inButton(stop(2), find.byType(CircularProgressIndicator)),
      findsOneWidget,
    );
    await finish(tester);
    expect(played(), 2);
    expect(texts().skip(2), ['Thank you!']);
    await finish(tester);
    await heardAll(tester);
    expect(played(), 3);
    expect(lit(tester), [2]);
    await heardAll(tester);
    expect(play(2), findsOneWidget);
    expect(played(), 3);

    await tap(tester, play(2));
    await heardAll(tester);
    await heardAll(tester);
    await heardAll(tester);
    expect(played(), 6);
    expect(texts(), hasLength(3));
    expect(play(2), findsOneWidget);
  });

  testWidgets('bấm lượt khác khi đang chờ: huỷ câu cũ, nó không phát muộn', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(1));
    await tap(tester, play(3));
    expect(engine.cancelled, {engine.requests.first.jobId});
    expect(play(1), findsOneWidget);
    expect(stop(3), findsOneWidget);

    await finish(tester, 0);
    expect(isPlaying(), isFalse);
    expect(lit(tester), isEmpty);
    await finish(tester, 1);
    expect(played(), 1);
    expect(lit(tester), [3]);

    // Đang phát mà bấm lượt khác thì tắt tiếng ngay, câu kế tiếp cũng bị huỷ.
    await tap(tester, play(2));
    expect(isPlaying(), isFalse);
    await finish(tester);
    expect(lit(tester), [2]);
    final next = engine.requests.last;
    await tap(tester, play(1));
    expect(engine.cancelled, contains(next.jobId));
    expect(lit(tester), [1]);
    await finish(tester);
    expect(played(), 3);
  });

  testWidgets('bấm nhanh nhiều lần: chỉ lần cuối có tác dụng, đọc một lần', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    final button = tester.getCenter(play(1));
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await settle(tester);
    expect(texts(), ['Good morning.']);
    await finish(tester);
    expect(played(), 1);
    expect(lit(tester), [1]);
    await tester.tapAt(button);
    await tester.tapAt(button);
    await tester.tapAt(button);
    await settle(tester);
    expect(isPlaying(), isFalse);
  });

  testWidgets('sửa lượt rồi bấm nghe ngay: đọc chữ mới, chữ cũ dừng', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(3));
    await finish(tester);
    expect(lit(tester), [3]);

    await tap(tester, find.text('Of course.'));
    expect(lit(tester), [3], reason: 'mới mở ra sửa, chữ chưa đổi');
    final line = find.descendant(
      of: find.byType(DialogueComposer),
      matching: find.byType(EditableText),
    );
    await tester.enterText(line, 'Of course, sir.');
    await tester.pump();
    await tester.tap(find.byTooltip('Dừng lượt 3'));
    await settle(tester);
    expect(texts().last, 'Of course, sir.');
    expect(find.text('Of course, sir.'), findsNWidgets(2));
    await finish(tester);
    expect(lit(tester), [3]);

    // Sửa tiếp trong lúc phát thì tự lưu xong là dừng.
    await tester.enterText(line, 'Of course, madam.');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(isPlaying(), isFalse);
    expect(play(3), findsOneWidget);
  });

  testWidgets('xoá, đổi người nói thì dừng; đổi chỗ thì nghe tiếp', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);

    // Đổi chỗ khi đang chờ.
    await tap(tester, play(1));
    final drag = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.reorder).first),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 20; i++) {
      await drag.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await drag.up();
    await settle(tester);
    expect(stop(3), findsOneWidget);
    await finish(tester);
    expect(lit(tester), [3]);

    // Xoá khi đang phát.
    await tester.fling(find.text('Good morning.'), const Offset(-400, 0), 1500);
    await settle(tester);
    expect(find.text('Good morning.'), findsNothing);
    expect(isPlaying(), isFalse);

    // Xoá khi đang chờ: model đọc xong cũng không phát.
    await tap(tester, play(2));
    await tester.fling(find.text('Of course.'), const Offset(-400, 0), 1500);
    await settle(tester);
    await finish(tester);
    expect(isPlaying(), isFalse);
    expect(played(), 1);

    // Đổi người nói là đổi giọng.
    await tap(tester, play(1));
    await finish(tester);
    expect(isPlaying(), isTrue);
    final turn = (await runDb(
      tester,
      () => segments.getByProject(projectId),
    )).single;
    await runDb(tester, () => segments.setSpeaker(turn.id, cast.first.id));
    await settle(tester);
    expect(isPlaying(), isFalse);
    await tap(tester, play(1));
    expect(engine.requests.last.voiceId, 'bf_emma');
  });

  testWidgets('đổi giọng nhân vật rồi nghe lại: đọc bằng giọng mới', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(1));
    await finish(tester);
    await heardAll(tester);
    await runDb(
      tester,
      () =>
          CharacterRepository(db)
              .update(cast.first.copyWith(voiceId: () => 'bf_isabella')),
    );
    await settle(tester);
    await tap(tester, play(1));
    expect(engine.requests.last.voiceId, 'bf_isabella');
    expect(texts(), ['Good morning.', 'Good morning.']);
  });

  testWidgets('chỉ có gói Nhẹ: đọc bằng giọng quy đổi của gói đó', (
    tester,
  ) async {
    downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.light,
    });
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(1));
    await tap(tester, play(3));
    await tap(tester, play(2));
    expect(
      [for (final r in engine.requests) r.voiceId],
      ['expr-voice-2-f', 'expr-voice-2-f', 'expr-voice-2-m'],
    );
  });

  testWidgets('chưa có gói, xoá gói khi đang nghe: báo và không phát', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(1));
    await finish(tester);
    await downloads.remove(VoicePack.standard);
    await settle(tester);
    expect(isPlaying(), isFalse);

    // Câu này còn trong cache nhưng không còn giọng nào để đọc bài.
    await tap(tester, play(1));
    expect(isPlaying(), isFalse);
    expect(texts(), hasLength(1));
    expect(
      find.text('Chưa có giọng đọc. Hãy tải gói giọng ở tab Giọng đọc.'),
      findsOneWidget,
    );
  });

  testWidgets('lượt chỉ có dấu câu, lỗi TTS, lỗi trình phát: báo lỗi rồi nghe '
      'lại được', (tester) async {
    await addDialogue(tester, ['...', 'Hello.']);
    await open(tester);
    await tap(tester, play(1));
    engine.fail(const TtsNothingToReadException());
    await settle(tester);
    expect(find.text('Chưa có chữ nào để đọc'), findsOneWidget);
    expect(play(1), findsOneWidget);

    await tap(tester, play(2));
    engine.fail(const TtsFailedException('x'));
    await settle(tester);
    expect(find.text('Không tạo được giọng đọc, thử lại'), findsOneWidget);
    expect(cache.entries, isEmpty);

    await tap(tester, play(2));
    players.last.broken = true;
    await finish(tester);
    expect(find.text('Không phát được giọng đọc, thử lại'), findsOneWidget);
    players.last.broken = false;
    await tap(tester, play(2));
    expect(lit(tester), [2]);
  });

  testWidgets('lỗi ở câu thứ hai: câu đầu phát hết rồi mới báo', (
    tester,
  ) async {
    await addDialogue(tester, ['Hello. 你好。 Bye.']);
    await open(tester);
    await tap(tester, play(1));
    await finish(tester);
    if (engine.requests.length < 2) fail('chưa tạo câu sau');
    engine.fail(const TtsUnreadableWordsException(['你好']));
    await settle(tester);
    expect(isPlaying(), isTrue);
    expect(find.textContaining('Chưa đọc được'), findsNothing);
    await heardAll(tester);
    expect(find.text('Chưa đọc được: 你好'), findsOneWidget);
    expect(play(1), findsOneWidget);
  });

  testWidgets('từ lạ được báo, kể cả khi câu lấy từ cache', (tester) async {
    await addDialogue(tester, ['Hi Zorblax. Bye Zorblax and Qwix.']);
    await open(tester);
    await tap(tester, play(1));
    engine.finish(null, ['Zorblax']);
    await settle(tester);
    expect(find.text('Từ lạ, hãy nghe lại: Zorblax'), findsOneWidget);
    engine.finish(null, ['Zorblax', 'Qwix']);
    await heardAll(tester);
    expect(find.text('Từ lạ, hãy nghe lại: Zorblax, Qwix'), findsOneWidget);
    await heardAll(tester);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(find.textContaining('Từ lạ'), findsNothing);

    await tap(tester, play(1));
    expect(find.text('Từ lạ, hãy nghe lại: Zorblax'), findsOneWidget);
    expect(texts(), hasLength(2));
  });

  testWidgets('cuộc gọi ngắt, app xuống nền: dừng cả lượt', (tester) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(2));
    await finish(tester);
    await finish(tester);
    // Câu sau đang chờ đọc cũng bị bỏ, không chiếm chỗ của việc khác.
    players.last.interrupt();
    await settle(tester);
    expect(engine.cancelled, contains(engine.requests.last.jobId));
    expect(isPlaying(), isFalse);
    expect(played(), 1);
    expect(play(2), findsOneWidget);

    await tap(tester, play(2));
    expect(isPlaying(), isTrue);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(isPlaying(), isFalse);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(isPlaying(), isFalse);
    expect(play(2), findsOneWidget);
  });

  testWidgets('rời màn soạn thì dừng, dù tab Giọng đọc đang giữ trình phát', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, find.byType(BackButton));
    await tester.tap(find.text('Giọng đọc'));
    await settle(tester);

    for (final leave in <void Function()>[
      () => Navigator.of(tester.element(find.byType(DialogueComposer))).pop(),
      // Không qua nút quay lại.
      () =>
          GoRouter.of(tester.element(find.byType(DialogueComposer)))
              .go(AppRoutes.voices),
    ]) {
      openEditor(tester);
      await settle(tester);
      await tap(tester, play(1));
      if (cache.entries.isEmpty) await finish(tester);
      expect(isPlaying(), isTrue);
      leave();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await settle(tester);
      expect(isPlaying(), isFalse);
    }

    // Rời màn khi đang chờ.
    openEditor(tester);
    await settle(tester);
    await tap(tester, play(3));
    await tap(tester, find.byType(BackButton));
    await finish(tester);
    expect(isPlaying(), isFalse);
  });

  testWidgets('mở bảng giọng thì dừng lượt đang nghe, bảng vẫn nghe được', (
    tester,
  ) async {
    await addDialogue(tester);
    await open(tester);
    await tap(tester, play(1));
    await finish(tester);
    await tap(tester, find.byTooltip('Nhân vật và giọng'));
    expect(isPlaying(), isFalse);
    await tap(tester, find.byTooltip('Nghe George'));
    await finish(tester);
    expect(isPlaying(), isTrue);
    // Màn soạn phía dưới vẽ lại không được làm tắt tiếng của bảng.
    await runDb(
      tester,
      () => segments.create(
        projectId: projectId,
        characterId: cast.first.id,
        content: 'More.',
      ),
    );
    await settle(tester);
    expect(isPlaying(), isTrue);
  });

  testWidgets('bấm mở bảng giọng khi dữ liệu còn đang đọc: chờ rồi mở', (
    tester,
  ) async {
    await addDialogue(tester);
    setScreen(tester, const Size(390, 1200));
    await pumpApp(
      tester,
      downloads: downloads,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        ...previewOverrides(engine, players, cache: cache),
        projectProvider.overrideWith((ref, id) async* {
          await Future<void>.delayed(const Duration(seconds: 3));
          yield* ref.watch(projectRepositoryProvider).watchById(id);
        }),
      ],
    );
    openEditor(tester);
    await settle(tester);
    await tester.tap(find.byTooltip('Nhân vật và giọng'));
    await tester.pump();
    // Bấm hai lần vẫn chỉ mở một bảng.
    await tester.tap(find.byTooltip('Nhân vật và giọng'));
    await settle(tester);
    expect(find.text('Xong'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(find.text('Xong'), findsOneWidget);
  });

  group('đoạn văn', () {
    const text =
        'We sell eggs for £2.50. It is close.\n\n***\n\nDr. Lee is here.';

    Future<void> openSentences(WidgetTester tester) async {
      await runDb(tester, () async {
        final project = await segments.createPassage(
          title: 'Farm',
          accent: ProjectAccent.uk,
          text: text,
        );
        projectId = project.id;
      });
      await open(tester);
      await tester.tap(find.byTooltip('Lựa chọn khác'));
      await settle(tester);
      await tester.tap(find.text('Xem trước dạng câu'));
      await settle(tester);
    }

    Finder play(int number) => find.byTooltip('Nghe câu $number');
    Finder stop(int number) => find.byTooltip('Dừng câu $number');

    testWidgets('nghe đúng câu đang hiện bằng giọng người đọc, có cache', (
      tester,
    ) async {
      await openSentences(tester);
      final spoken = {
        1: ('We sell eggs for £2.50.', 'We sell eggs for two pounds fifty.'),
        2: ('It is close.', 'It is close.'),
        4: ('Dr. Lee is here.', 'Doctor Lee is here.'),
      };
      for (final MapEntry(key: number, value: (shown, read))
          in spoken.entries) {
        expect(find.text(shown), findsOneWidget);
        await tap(tester, play(number));
        expect(engine.requests.last.text, read);
        expect(engine.requests.last.voiceId, 'bf_emma');
        expect(stop(number), findsOneWidget);
        await finish(tester);
        expect(isPlaying(), isTrue);
        await heardAll(tester);
      }
      await tap(tester, play(1));
      expect(isPlaying(), isTrue);
      expect(texts(), hasLength(3));
    });

    testWidgets('bấm câu khác thì huỷ câu cũ; rời màn thì dừng', (
      tester,
    ) async {
      await openSentences(tester);
      await tap(tester, play(1));
      await tap(tester, play(2));
      expect(play(1), findsOneWidget);
      await finish(tester, 0);
      expect(isPlaying(), isFalse);
      await finish(tester, 1);
      expect(isPlaying(), isTrue);
      await tap(tester, find.byType(BackButton));
      expect(isPlaying(), isFalse);
      expect(find.text('Soạn đoạn văn'), findsOneWidget);
    });

    testWidgets('chưa có gói: báo cách tải', (tester) async {
      downloads = FakeVoicePackDownloads();
      await openSentences(tester);
      await tap(tester, play(1));
      expect(engine.requests, isEmpty);
      expect(find.textContaining('Hãy tải gói giọng'), findsOneWidget);
    });
  });

  for (final (size, scale) in [
    (const Size(320, 700), 1.0),
    (const Size(320, 700), 2.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('bố cục ${size.width.toInt()} dp, chữ ${scale}x: không tràn, '
        'chạm được', (tester) async {
      final handle = tester.ensureSemantics();
      await addDialogue(tester);
      await open(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      await tap(tester, play(1));
      await finish(tester);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      // Nút nghe là một nút riêng, không bị gộp vào bong bóng.
      expect(
        tester.getSemantics(stop(1)),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          tooltip: 'Dừng lượt 1',
          label: '',
        ),
      );
      handle.dispose();
    });
  }
}
