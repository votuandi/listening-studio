import 'dart:async';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/app/theme/app_theme_extensions.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/domain/character.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/features/player/lesson_controller.dart';
import 'package:listening_studio/features/player/transcript_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_render.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

const _rate = 24000;

void main() {
  late AppDatabase db;
  late FakeLessonPlayer player;
  late Project project;
  late List<Character> cast;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    player = FakeLessonPlayer();
  });

  /// Hội thoại [count] câu: hai câu một lượt, bốn nhân vật nói lần lượt. Câu
  /// thứ i bắt đầu ở giây thứ i × 2; câu số 5 chỉ có dấu câu.
  Timeline dialogue(int count) => Timeline(
    sampleRate: _rate,
    sampleCount: count * 2 * _rate,
    sentences: [
      for (var i = 0; i < count; i++)
        TimelineSentence(
          sampleRate: _rate,
          segmentId: i ~/ 2,
          characterId: cast[i ~/ 2 % cast.length].id,
          text: i == 5 ? '...' : 'This is line number $i.',
          startSample: i * 2 * _rate,
          endSample: i * 2 * _rate + (i == 5 ? 0 : _rate),
          unknownWords: const [],
        ),
    ],
  );

  Future<void> open(
    WidgetTester tester, {
    int count = 30,
    Timeline Function()? timeline,
    Duration position = Duration.zero,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool fromLibrary = false,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await runDb(tester, () async {
      project = await ProjectRepository(db).create(
        title: 'Hotel booking',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      cast = [
        for (final name in ['Receptionist', 'Guest', 'Manager', 'Porter'])
          await CharacterRepository(db)
              .create(projectId: project.id, name: name),
      ];
      if (fromLibrary) await saveFakeAudio(db, project.id);
    });
    final lesson = (
      directory: 'a',
      wavPath: '/a.wav',
      timeline: timeline?.call() ?? dialogue(count),
      position: position,
    );
    await pumpApp(
      tester,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        lessonPlayerProvider.overrideWithValue(player),
        lessonProvider.overrideWith((ref, id) => Stream.value(lesson)),
        lessonPeaksProvider.overrideWith(
          (ref, path) async => [for (var i = 0; i < 56; i++) (i % 7) / 7],
        ),
      ],
    );
    await settle(tester);
    if (fromLibrary) {
      await tester.tap(find.byTooltip('Nghe Hotel booking'));
    } else {
      expect(find.byTooltip('Nghe Hotel booking'), findsNothing);
      unawaited(
        GoRouter.of(tester.element(find.byType(NavigationBar)))
            .push<void>(AppRoutes.player(project.id)),
      );
    }
    await settle(tester);
  }

  Finder line(int index) =>
      find.textContaining('This is line number $index.', findRichText: true);

  bool isCurrent(WidgetTester tester, int index) => tester
      .widgetList<Semantics>(
        find.ancestor(of: line(index), matching: find.byType(Semantics)),
      )
      .any((s) => s.properties.selected ?? false);

  bool isOnScreen(WidgetTester tester, int index) => tester
      .getRect(find.byType(TranscriptView))
      .overlaps(tester.getRect(line(index)));

  Future<void> moveTo(WidgetTester tester, int seconds) async {
    player.moveTo(Duration(seconds: seconds));
    await settle(tester);
  }

  testWidgets('tự phát; câu đang phát được tô; bấm câu thì nhảy; đổi tốc độ; '
      'Back thì dừng', (tester) async {
    await open(tester);
    expect(player.calls, ['load /a.wav 0 1.0x', 'play']);
    expect(find.text('Hotel booking'), findsOneWidget);
    expect(find.text('4 nhân vật · 1:00'), findsOneWidget);
    expect(isCurrent(tester, 0), isTrue);

    await tester.ensureVisible(line(12));
    await settle(tester);
    await tester.tap(line(12));
    await settle(tester);
    expect(player.calls.last, 'seek 24000');
    expect(isCurrent(tester, 12), isTrue);
    expect(isCurrent(tester, 0), isFalse);

    await tester.tap(find.byTooltip('Tạm dừng'));
    await settle(tester);
    await tester.tap(find.byTooltip('Lùi 5 giây'));
    await settle(tester);
    expect(player.calls.last, 'seek 19000');
    expect(isCurrent(tester, 9), isTrue);
    await tester.tap(find.byTooltip('Tới 5 giây'));
    await settle(tester);
    expect(player.calls.last, 'seek 24000');
    expect(player.playback.isPlaying, isFalse);
    await tester.tap(find.byTooltip('Phát'));
    await settle(tester);
    expect(player.playback.isPlaying, isTrue);

    await tester.tap(find.text('1.0x'));
    await settle(tester);
    await tester.tap(find.text('0.75x'));
    await settle(tester);
    expect(player.calls.last, 'speed 0.75');
    expect(find.text('0.75x'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pump();
    expect(player.calls.last, 'stop');
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kéo thanh tua chỉ nhảy một lần khi thả tay', (tester) async {
    await open(tester);
    player.calls.clear();
    final slider = tester.getRect(find.byType(Slider));
    final gesture = await tester.startGesture(slider.center);
    await gesture.moveTo(Offset(slider.left + slider.width * 0.6, slider.top));
    await tester.pump();
    await gesture.moveTo(Offset(slider.left + slider.width * 0.7, slider.top));
    await tester.pump();
    expect(player.calls, isEmpty);
    await gesture.up();
    await settle(tester);
    expect(player.calls, hasLength(1));
    expect(player.playback.position.inSeconds, closeTo(42, 1));
  });

  testWidgets('mở lại bài: hiện và cuộn tới câu đang nghe dở', (tester) async {
    await open(tester, position: const Duration(seconds: 40));
    expect(player.calls.first, 'load /a.wav 40000 1.0x');
    expect(isCurrent(tester, 20), isTrue);
    expect(isOnScreen(tester, 20), isTrue);
  });

  testWidgets('tự cuộn theo câu đang phát nhưng không giành với người đang '
      'xem chỗ khác', (tester) async {
    await open(tester);
    for (var i = 1; i <= 14; i++) {
      await moveTo(tester, i * 2);
    }
    expect(isOnScreen(tester, 14), isTrue);
    expect(isOnScreen(tester, 0), isFalse);

    // Giữ tay kéo về đầu: các câu kế tiếp không kéo màn đi.
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TranscriptView)),
    );
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
    }
    await moveTo(tester, 30);
    expect(isOnScreen(tester, 0), isTrue);
    await gesture.up();
    await settle(tester);
    await moveTo(tester, 32);
    await moveTo(tester, 34);
    expect(isOnScreen(tester, 0), isTrue);
    expect(isCurrent(tester, 17), isTrue);

    // Tự nhảy thì phải thấy chỗ mới.
    await tester.tap(find.byTooltip('Tới 5 giây'));
    await settle(tester);
    expect(isOnScreen(tester, 19), isTrue);
    await moveTo(tester, 40);
    expect(isOnScreen(tester, 20), isTrue);
  });

  testWidgets('tên nhân vật ở câu đầu mỗi lượt, đúng màu của màn soạn; câu chỉ '
      'có dấu câu không bấm được', (tester) async {
    await open(tester, count: 8, size: const Size(390, 1400));
    final context = tester.element(find.byType(TranscriptView));
    final colors = CharacterColors.of(context).colors;
    for (final (i, character) in cast.indexed) {
      final text = tester.widget<RichText>(line(i * 2));
      final span = (text.text as TextSpan).children!.first as TextSpan;
      final name = span.children!.first as TextSpan;
      expect(name.text, '${character.name}: ');
      expect(name.style!.color, colors[character.colorIndex].text);
    }
    expect({for (final c in cast) c.colorIndex}, hasLength(4));
    expect(find.textContaining('Guest', findRichText: true), findsOneWidget);

    player.calls.clear();
    await tester.tap(find.text('...', findRichText: true));
    await settle(tester);
    expect(player.calls, isEmpty);
  });

  testWidgets('nhân vật bị xoá sau khi tạo bài: vẫn nghe và đọc được', (
    tester,
  ) async {
    await open(tester, count: 8, size: const Size(390, 1400));
    await runDb(
      tester,
      () => CharacterRepository(db).delete(cast[1].id, deleteTurns: true),
    );
    await settle(tester);
    expect(find.textContaining('Nhân vật đã xoá: '), findsOneWidget);
    expect(find.textContaining('Guest: '), findsNothing);
  });

  testWidgets('đoạn văn một câu: không có tên người đọc', (tester) async {
    await open(
      tester,
      timeline: () => (TimelineBuilder(
        sampleRate: _rate,
      )..add(segmentId: 1, text: 'One.', sampleCount: _rate * 3)).build(),
    );
    expect(find.text('Đoạn văn · 0:03'), findsOneWidget);
    expect(find.text('One.', findRichText: true), findsOneWidget);
    player.finish();
    await settle(tester);
    expect(find.byTooltip('Phát'), findsOneWidget);
    expect(find.text('0:03'), findsNWidgets(2));
  });

  testWidgets('hỏng khi đang phát thì báo, bấm phát lại được', (tester) async {
    await open(tester);
    player.fail();
    await settle(tester);
    expect(find.text('Không phát được bài nghe, thử lại'), findsOneWidget);
    await tester.tap(find.byTooltip('Phát'));
    await settle(tester);
    expect(find.byTooltip('Tạm dừng'), findsOneWidget);
  });

  testWidgets('thẻ ở Thư viện mở được trình phát', (tester) async {
    await open(tester, fromLibrary: true);
    expect(find.byType(TranscriptView), findsOneWidget);
    expect(player.playback.isPlaying, isTrue);
  });

  for (final brightness in Brightness.values) {
    for (final (size, scale) in [
      (const Size(320, 640), 1.0),
      (const Size(320, 760), 2.0),
      (const Size(844, 390), 1.0),
    ]) {
      testWidgets('bố cục ${size.width.toInt()} dp, chữ ${scale}x, nền '
          '${brightness.name}: không tràn, đọc và bấm được', (tester) async {
        final handle = tester.ensureSemantics();
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await open(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        expect(isOnScreen(tester, 0), isTrue);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  }
}
