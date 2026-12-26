import 'dart:async';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/render/lesson_renderer.dart';
import 'package:listening_studio/core/render/render_queue.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/dialogue_import.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/import/import_preview_screen.dart';
import 'package:listening_studio/features/player/lesson_controller.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_render.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _sentence = "I'd like to book a double room for two nights, please.";

void main() {
  late AppDatabase db;
  late SegmentRepository segments;
  late FakeRenderQueue queue;
  late FakeLessonPlayer player;
  late FakeVoicePackDownloads downloads;
  late int projectId;
  late int otherId;
  late int guestId;
  Lesson? lesson;
  var asked = 0;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    segments = SegmentRepository(db);
    queue = FakeRenderQueue();
    player = FakeLessonPlayer();
    downloads = FakeVoicePackDownloads(const VoicePackReady(), {
      VoicePack.standard,
    });
    final timeline = TimelineBuilder(sampleRate: 24000)
      ..add(segmentId: 1, characterId: 1, text: 'Hi.', sampleCount: 24000 * 61)
      ..add(
        segmentId: 2,
        characterId: 2,
        text: 'I am Nguyen.',
        sampleCount: 24000,
        unknownWords: ['Nguyen'],
      );
    lesson = (wavPath: '/a.wav', timeline: timeline.build());
    asked = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 1200),
    double textScale = 1,
    Future<void> Function()? askPermission,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await runDb(tester, () async {
      final project = await ProjectRepository(db).create(
        title: 'Hotel booking',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      projectId = project.id;
      final guest = await CharacterRepository(db)
          .create(projectId: projectId, name: 'Guest');
      guestId = guest.id;
      await segments.create(
        projectId: projectId,
        characterId: guestId,
        content: _sentence,
      );
      final other = await segments.createPassage(
        title: 'Farm',
        accent: ProjectAccent.uk,
        text: 'One.',
      );
      otherId = other.id;
    });
    await pumpApp(
      tester,
      downloads: downloads,
      askNotificationPermission: askPermission ?? () async => asked++,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        renderQueueProvider.overrideWith(() => queue),
        lessonPlayerProvider.overrideWithValue(player),
        lessonProvider.overrideWith((ref, id) async => lesson),
      ],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.editor(projectId)),
    );
    await settle(tester);
  }

  final create = find.text('Tạo âm thanh');
  final stopButton = find.text('Dừng tạo');
  final onRenderScreen = find.text('Đang tạo bài nghe');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> put(WidgetTester tester, RenderStatus? status) async {
    queue.put(projectId, status);
    await settle(tester);
  }

  RenderRunning reading({
    int done = 15,
    Duration? remaining = const Duration(seconds: 65),
    int? regenerated,
  }) => RenderRunning(
    RenderProgress(
      stage: RenderStage.reading,
      done: done,
      total: 24,
      text: _sentence,
      characterId: guestId,
      remaining: remaining,
      regenerated: regenerated,
    ),
  );

  testWidgets('hành trình: bấm tạo, xem tiến trình, dừng thì về màn soạn, tạo '
      'lại, xong thì tự mở màn nghe', (tester) async {
    await open(tester);
    await tester.tap(create);
    await tester.tap(create, warnIfMissed: false);
    await settle(tester);
    expect(onRenderScreen, findsOneWidget);
    expect(queue.calls, ['start']);
    expect(asked, 1);
    expect(find.text('Hotel booking · Anh-Anh'), findsOneWidget);
    expect(find.text('Đang chờ tới lượt'), findsOneWidget);

    await put(tester, const RenderRunning(RenderProgress()));
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Đang ước tính thời gian còn lại'), findsOneWidget);
    await put(tester, reading());
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('Câu 16/24'), findsOneWidget);
    expect(find.text('Còn khoảng 1 phút'), findsOneWidget);
    expect(find.text('Đang đọc · Guest'), findsOneWidget);
    expect(find.text('“$_sentence”'), findsOneWidget);
    expect(find.textContaining('khoá màn hình'), findsOneWidget);
    expect(find.textContaining('Tạo lại'), findsNothing);
    await put(tester, reading(regenerated: 1));
    expect(find.text('Tạo lại 1 câu'), findsOneWidget);

    await tap(tester, stopButton);
    expect(
      find.text(
        'Phần đã tạo (15/24 câu) được giữ lại. Lần sau chỉ tạo tiếp phần còn '
        'thiếu.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Tiếp tục tạo'));
    expect(queue.calls, ['start']);
    await tap(tester, stopButton);
    await tap(tester, find.text('Dừng'));
    expect(queue.calls, ['start', 'cancel']);
    expect(onRenderScreen, findsNothing);
    expect(create, findsOneWidget);

    await tap(tester, create);
    await put(tester, reading(done: 23, remaining: const Duration(seconds: 9)));
    expect(find.text('Còn chưa đến 1 phút'), findsOneWidget);
    // Hộp thoại đang mở thì cũng đóng theo.
    await tap(tester, stopButton);
    await put(tester, const RenderDone('Hotel booking'));
    expect(find.text('Dừng tạo bài nghe?'), findsNothing);
    expect(find.text('Bài nghe'), findsOneWidget);
    expect(find.text('Dài 1:02'), findsOneWidget);
    expect(find.textContaining('Câu 2: Nguyen'), findsOneWidget);

    await tap(tester, find.text('Nghe bài'));
    expect(player.calls, ['play /a.wav']);
    await tap(tester, find.text('Tạm dừng'));
    expect(find.text('Nghe bài'), findsOneWidget);
    player.broken = true;
    await tap(tester, find.text('Nghe bài'));
    expect(find.textContaining('Không phát được'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(create, findsOneWidget);
  });

  testWidgets('bấm Tạo ngay sau khi gõ: lưu chữ trước khi tạo', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText).last, 'Just typed.');
    await tester.pump();
    await tap(tester, create);
    expect(queue.calls, ['start']);
    final draft = await runDb(tester, () => segments.readDraft(projectId));
    expect(draft.text, 'Just typed.');
  });

  testWidgets('từ chối thông báo thì vẫn tạo', (tester) async {
    await open(tester, askPermission: () => Future.error(Exception('không')));
    await tap(tester, create);
    expect(queue.calls, ['start']);
    expect(onRenderScreen, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chưa có gói: không tạo, có nút mở màn gói giọng', (
    tester,
  ) async {
    downloads = FakeVoicePackDownloads();
    await open(tester);
    await tap(tester, create);
    expect(queue.calls, isEmpty);
    expect(find.textContaining('Gói giọng đọc chưa có'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsOneWidget);
  });

  testWidgets('rời màn thì vẫn tạo; mở lại thấy tiến trình; xong khi ở màn '
      'khác thì báo và mở được', (tester) async {
    await open(tester);
    await tap(tester, create);
    await put(tester, reading());
    await tap(tester, find.byType(BackButton));
    expect(queue.calls, ['start']);
    expect(create, findsOneWidget);
    await tap(tester, create);
    expect(find.text('62%'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    await put(tester, const RenderDone('Hotel booking'));
    expect(find.text('Đã tạo xong: Hotel booking'), findsOneWidget);
    await tap(tester, find.text('Mở'));
    expect(find.text('Nghe bài'), findsOneWidget);
  });

  testWidgets(
    'xong đúng lúc màn đang đóng: không đóng nhầm màn khác, vẫn báo',
    (tester) async {
      await open(tester);
      await tap(tester, create);
      await put(tester, reading());
      await tester.tap(find.byType(BackButton));
      // App ra nền ngay nên hiệu ứng đóng màn chưa chạy hết.
      await tester.pump(const Duration(milliseconds: 20));
      await put(tester, const RenderDone('Hotel booking'));
      expect(tester.takeException(), isNull);
      expect(create, findsOneWidget);
      expect(find.text('Đã tạo xong: Hotel booking'), findsOneWidget);
    },
  );

  /// Các màn có thể nằm trên màn tiến trình: trình phát bài khác (nút "Mở" của
  /// thông báo), xem trước import và màn soạn (mở tệp được chia sẻ).
  final covers = <String, void Function(BuildContext context)>{
    'trình phát bài khác': (context) =>
        unawaited(GoRouter.of(context).push(AppRoutes.player(otherId))),
    'xem trước import': (context) => unawaited(
      showImportPreview(
        context,
        fileName: 'Unit 6.csv',
        sheets: const [
          ImportSheet(
            name: 'Unit 6',
            rows: [
              ImportRow(number: 1, speaker: 'Tom', line: 'Hi.', wordCount: 1),
            ],
            hasHeader: false,
          ),
        ],
        onImport: (_) async => true,
      ),
    ),
    'màn soạn': (context) =>
        unawaited(GoRouter.of(context).push(AppRoutes.editor(otherId))),
  };
  final endings = <String, RenderStatus?>{
    'xong': const RenderDone('Hotel booking'),
    'lỗi': const RenderFailed('Hotel booking', RenderNotSavedException()),
    'bị huỷ hoặc bài bị xoá': null,
  };

  for (final MapEntry(key: cover, value: push) in covers.entries) {
    for (final MapEntry(key: ending, value: status) in endings.entries) {
      testWidgets('$cover nằm trên, job $ending: không đụng tới màn đó, quay '
          'lại mới chuyển', (tester) async {
        await open(tester);
        await tap(tester, create);
        await put(tester, reading());
        push(tester.element(stopButton));
        await settle(tester);
        expect(stopButton, findsNothing);
        final screen = tester.element(find.byType(BackButton));

        await put(tester, status);
        expect(tester.takeException(), isNull);
        expect(tester.element(find.byType(BackButton)), same(screen));
        expect(
          find.text('Đã tạo xong: Hotel booking'),
          status is RenderDone ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Chưa tạo được: Hotel booking'),
          status is RenderFailed ? findsOneWidget : findsNothing,
        );

        await tap(tester, find.byType(BackButton));
        expect(tester.takeException(), isNull);
        expect(stopButton, findsNothing);
        expect(
          find.text('Nghe bài'),
          status is RenderDone ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Chưa tạo được bài nghe'),
          status is RenderFailed ? findsOneWidget : findsNothing,
        );
        expect(create, status == null ? findsOneWidget : findsNothing);
      });
    }
  }

  for (final MapEntry(key: ending, value: status) in endings.entries) {
    testWidgets('hộp thoại dừng đang mở, job $ending: chỉ đóng hộp thoại', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, create);
      await put(tester, reading());
      await tap(tester, stopButton);
      expect(find.text('Dừng tạo bài nghe?'), findsOneWidget);
      await put(tester, status);
      expect(tester.takeException(), isNull);
      expect(find.text('Dừng tạo bài nghe?'), findsNothing);
      // Đang xem đúng bài thì không cần thông báo nữa.
      expect(find.byType(SnackBar), findsNothing);
      expect(switch (status) {
        RenderDone() => find.text('Nghe bài'),
        RenderFailed() => find.text('Chưa tạo được bài nghe'),
        _ => create,
      }, findsOneWidget);
      await tap(tester, find.byType(BackButton));
      expect(
        status == null ? find.byType(NavigationBar) : create,
        findsOneWidget,
      );
    });
  }

  for (final answer in ['Dừng', 'Tiếp tục tạo']) {
    testWidgets('màn khác nằm trên cả hộp thoại dừng, job xong: giữ nguyên, '
        'quay lại chọn "$answer" thì sang màn nghe', (tester) async {
      await open(tester);
      await tap(tester, create);
      await put(tester, reading());
      await tap(tester, stopButton);
      covers['xem trước import']!(tester.element(stopButton));
      await settle(tester);
      await put(tester, const RenderDone('Hotel booking'));
      expect(find.byType(ImportPreviewScreen), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text(answer));
      expect(tester.takeException(), isNull);
      expect(find.text('Dừng tạo bài nghe?'), findsNothing);
      expect(find.text('Nghe bài'), findsOneWidget);
    });
  }

  testWidgets('xong khi trình phát bài khác nằm trên, bấm Mở để nghe: quay lại '
      'thì về màn soạn, không mở nghe lần nữa', (tester) async {
    await open(tester);
    await tap(tester, create);
    await put(tester, reading());
    covers['trình phát bài khác']!(tester.element(stopButton));
    await settle(tester);
    await put(tester, const RenderDone('Hotel booking'));
    await tap(tester, find.text('Mở'));
    expect(find.text('Nghe bài'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text('Nghe bài'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(tester.takeException(), isNull);
    expect(find.text('Nghe bài'), findsNothing);
    expect(create, findsOneWidget);
  });

  testWidgets('hỏng khi màn khác nằm trên: nút Xem mở được màn báo lỗi', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, create);
    await put(tester, reading());
    covers['trình phát bài khác']!(tester.element(stopButton));
    await settle(tester);
    await put(tester, endings['lỗi']);
    await tap(tester, find.text('Xem'));
    expect(find.text('Chưa tạo được bài nghe'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text('Nghe bài'), findsOneWidget);
  });

  testWidgets('câu lỗi: báo số câu, lượt và nội dung; thử lại được', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, create);
    await put(
      tester,
      const RenderFailed(
        'Hotel booking',
        RenderSentenceException(
          number: 3,
          turn: 2,
          text: 'Bad one.',
          cause: TtsFailedException('x'),
        ),
      ),
    );
    expect(find.textContaining('Câu 3 (lượt 2)'), findsOneWidget);
    expect(find.text('“Bad one.”'), findsOneWidget);
    await tap(tester, find.text('Thử lại'));
    expect(queue.calls, ['start', 'start']);
    await put(
      tester,
      const RenderFailed('Hotel booking', RenderNotEnoughSpaceException()),
    );
    expect(find.textContaining('không đủ chỗ'), findsOneWidget);
    await tap(tester, find.text('Quay lại sửa bài'));
    expect(create, findsOneWidget);

    // Hỏng khi đang ở màn khác.
    await put(
      tester,
      const RenderFailed('Hotel booking', RenderNoVoiceException()),
    );
    await tap(tester, find.text('Xem'));
    expect(find.textContaining('vừa bị xoá'), findsOneWidget);
    // Tạo lại không ngầm chạy khi chỉ mở xem.
    expect(queue.calls, ['start', 'start']);
  });

  testWidgets('mở màn nghe khi chưa có bài', (tester) async {
    lesson = null;
    await open(tester);
    GoRouter.of(tester.element(create)).go(AppRoutes.player(projectId));
    await settle(tester);
    expect(find.text('Chưa có bài nghe'), findsOneWidget);
  });

  testWidgets('iOS nói đúng giới hạn chạy nền', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await open(tester);
    await tap(tester, create);
    await put(tester, reading());
    expect(find.textContaining('khoá màn hình'), findsNothing);
    expect(find.textContaining('30 giây'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  for (final (size, scale) in [
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 2.0),
    (const Size(844, 390), 1.0),
  ]) {
    testWidgets('bố cục ${size.width.toInt()} dp, chữ ${scale}x: không tràn, '
        'đủ tương phản', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, size: size, textScale: scale);
      await tester.ensureVisible(create);
      await settle(tester);
      await tap(tester, create);
      expect(stopButton, findsOneWidget);
      for (final status in [
        const RenderWaiting(),
        reading(regenerated: 24),
        const RenderFailed(
          'Hotel booking',
          RenderSentenceException(
            number: 3,
            turn: 2,
            text: _sentence,
            cause: TtsFailedException('x'),
          ),
        ),
        const RenderDone('Hotel booking'),
      ]) {
        await put(tester, status);
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
      handle.dispose();
    });
  }
}
