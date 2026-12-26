import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/voices/voice_tile.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';

import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

void main() {
  initIntegrationTest();

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.ensureVisible(finder.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder.last);
    // Bảng trượt mở hoặc đóng xong. Không dùng pumpAndSettle vì nút nghe có
    // vòng xoay trong lúc model tạo câu.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Finder change(String name) => find.byTooltip('Đổi giọng của $name');
  Finder voiceOf(String name, String voice) =>
      find.descendant(of: change(name), matching: find.text(voice));

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(App)));

  /// Hội thoại ba người chưa ai có giọng, như bài tạo từ bản app cũ.
  Future<void> addDialogue(WidgetTester tester) async {
    final read = container(tester).read;
    final project = await read(projectRepositoryProvider).create(
      title: 'Hotel booking',
      type: ProjectType.dialogue,
      accent: ProjectAccent.uk,
    );
    for (final (name, line) in [
      ('Receptionist', 'Good morning.'),
      ('Guest', "I'd like to book a room for two nights. Is it possible?"),
      ('Manager', 'Of course.'),
    ]) {
      final character = await read(characterRepositoryProvider)
          .create(projectId: project.id, name: name);
      await read(
        segmentRepositoryProvider,
      ).create(projectId: project.id, characterId: character.id, content: line);
    }
  }

  testWidgets('gán sẵn, đổi một giọng, đổi vùng cả bài; mở lại app còn đúng', (
    tester,
  ) async {
    await useDatabaseFile();
    Future<void> open() => openApp(
      tester,
      openConnection: openDatabaseFile,
      downloads: const StaticDownloads({VoicePack.standard}),
    );
    List<String> stale() => [
      for (final bubble in tester.widgetList<DialogueBubble>(
        find.byType(DialogueBubble),
      ))
        if (bubble.isStale) bubble.characterName,
    ];

    await open();
    await addDialogue(tester);
    await tap(tester, find.text('Hotel booking'));
    await tap(tester, find.byTooltip('Nhân vật và giọng'));
    await waitFor(tester, voiceOf('Receptionist', 'Emma'));
    expect(voiceOf('Guest', 'George'), findsOneWidget);
    expect(voiceOf('Manager', 'Isabella'), findsOneWidget);
    // Bài đã tạo rồi thì đổi giọng mới cần tạo lại.
    final audios = container(tester).read(projectAudioRepositoryProvider);
    await audios.save(
      (await audios.readScript(1, VoicePack.standard))!,
      directory: 'none',
      duration: const Duration(seconds: 1),
    );

    await tap(tester, change('Guest'));
    await tap(tester, find.widgetWithText(VoiceTile, 'Fable'));
    await tap(tester, find.widgetWithText(AppButton, 'Chọn Fable'));
    await waitFor(tester, voiceOf('Guest', 'Fable'));
    expect(stale(), ['Guest']);

    await tap(tester, find.text('Mỹ'));
    await waitFor(tester, voiceOf('Receptionist', 'Heart'));
    expect(voiceOf('Guest', 'Fenrir'), findsOneWidget);
    await tap(tester, find.text('Xong'));
    expect(stale(), ['Receptionist', 'Guest', 'Manager']);

    await closeApp(tester);
    await open();
    expect(find.text('Cần tạo lại'), findsOneWidget);
    await tap(tester, find.text('Hotel booking'));
    await waitFor(tester, find.byType(DialogueBubble));
    expect(stale(), ['Receptionist', 'Guest', 'Manager']);
    await tap(tester, find.byTooltip('Nhân vật và giọng'));
    await waitFor(tester, voiceOf('Guest', 'Fenrir'));
    await closeApp(tester);
  });

  testWidgets(
    'model thật: nghe câu đầu của nhân vật bằng giọng khác, đóng bảng thì dừng',
    (tester) async {
      final store = await openStore();
      await installPack(store, VoicePack.standard);
      await openApp(
        tester,
        downloads: const StaticDownloads({VoicePack.standard}),
        ttsBackends: installedPackBackends(() async => store),
      );
      await addDialogue(tester);
      await tap(tester, find.text('Hotel booking'));
      await tap(tester, find.byTooltip('Nhân vật và giọng'));
      await tap(tester, change('Guest'));
      final player = container(tester).read(pcmPlayerProvider);
      await tap(tester, find.byTooltip('Nghe Fable'));
      await waitUntil(
        tester,
        () => player.isPlaying,
        () => 'Fable không phát',
        timeout: const Duration(minutes: 2),
      );
      final start = player.position;
      await waitUntil(
        tester,
        () => player.position > start + const Duration(milliseconds: 300),
        () => 'vị trí phát không tiến, ${player.position}',
      );
      await tester.tap(find.byTooltip('Đóng').last);
      // Hạn ngắn hơn câu đang phát, để đọc hết câu không bị nhầm là đã dừng.
      await waitUntil(
        tester,
        () => !player.isPlaying,
        () => 'vẫn phát',
        timeout: const Duration(seconds: 1),
      );
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
