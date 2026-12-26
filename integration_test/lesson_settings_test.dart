import 'dart:io';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Tốc độ và khoảng nghỉ với model thật, tệp thật.
void main() {
  initIntegrationTest();

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.ensureVisible(finder.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder.last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
  }

  T read<T>(WidgetTester tester, ProviderListenable<T> provider) =>
      ProviderScope.containerOf(tester.element(find.byType(App)))
          .read(provider);

  testWidgets(
    'đổi tốc độ một nhân vật chỉ đọc lại lượt của người đó và đọc chậm hơn '
    'thật; đổi khoảng nghỉ thì ghép lại, không cần câu nào trong cache',
    (tester) async {
      final models = await openStore();
      await installPack(models, VoicePack.standard);
      await openApp(
        tester,
        downloads: const StaticDownloads({VoicePack.standard}),
        ttsBackends: installedPackBackends(() async => models),
      );
      final project = await read(tester, projectRepositoryProvider).create(
        title: 'Hotel booking',
        type: ProjectType.dialogue,
        accent: ProjectAccent.uk,
      );
      final segments = read(tester, segmentRepositoryProvider);
      final cast = [
        for (final name in ['Receptionist', 'Guest'])
          await read(
            tester,
            characterRepositoryProvider,
          ).create(projectId: project.id, name: name),
      ];
      for (final (i, line) in [
        'Good morning. How can I help you today?',
        "I'd like to book a double room for three nights, please.",
        'Of course.',
      ].indexed) {
        await segments.create(
          projectId: project.id,
          characterId: cast[i % 2].id,
          content: line,
        );
      }
      final cache = read(tester, audioCacheRepositoryProvider);
      final audios = read(tester, projectAudioRepositoryProvider);
      final store = await read(tester, projectAudioStoreProvider.future);

      /// Tạo xong thì tự mở trình phát; dừng rồi quay về màn soạn.
      Future<(Timeline, Uint8List)> create() async {
        await tap(tester, find.text('Tạo âm thanh'));
        await waitFor(tester, find.text('TRANSCRIPT'));
        await tap(tester, find.byTooltip('Tạm dừng'));
        await tap(tester, find.byType(BackButton));
        await waitFor(tester, find.byTooltip('Cài đặt bài nghe'));
        final row = (await audios.find(project.id))!;
        return (
          (await store.readTimeline(row.directory))!,
          File(store.wavPath(row.directory)).readAsBytesSync(),
        );
      }

      Uint8List samples((Timeline, Uint8List) audio, int index) {
        final sentence = audio.$1.sentences[index];
        return Uint8List.sublistView(
          audio.$2,
          44 + sentence.startSample * 2,
          44 + sentence.endSample * 2,
        );
      }

      await tap(tester, find.text('Hotel booking'));
      final normal = await create();
      expect(await cache.getAll(), hasLength(4));

      await tap(tester, find.byTooltip('Cài đặt bài nghe'));
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.byTooltip('Cho Guest đọc chậm lại'));
      }
      await waitFor(tester, find.text('Cần tạo lại âm thanh'));
      await tap(tester, find.text('Áp dụng'));
      final slower = await create();
      // Chỉ có thêm đúng một câu.
      expect(await cache.getAll(), hasLength(5));
      for (final other in [0, 1, 3]) {
        expect(samples(slower, other), samples(normal, other));
      }
      final ratio = samples(slower, 2).length / samples(normal, 2).length;
      debugPrint('0.85x: dài gấp ${ratio.toStringAsFixed(3)}');
      expect(ratio, inInclusiveRange(1.08, 1.3));

      // Không còn câu nào trong cache mà vẫn ghép lại được.
      await cache.deleteAll();
      await tap(tester, find.byTooltip('Cài đặt bài nghe'));
      final slider = find.byType(Slider);
      for (final index in [2, 3]) {
        await tester.ensureVisible(slider.at(index));
        await tester.pump(const Duration(milliseconds: 300));
        // Chạm giữa thanh là 2,5 giây.
        await tester.tap(slider.at(index));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await waitFor(tester, find.text('Chỉ cần ghép lại, không phải đọc lại'));
      await tap(tester, find.text('Đặt làm mặc định cho bài mới'));
      await waitFor(tester, find.text('Đang là mặc định cho bài mới'));
      await tap(tester, find.text('Áp dụng'));
      await waitFor(tester, find.text('Chỉ cần ghép lại'));
      final mixed = await create();
      expect(await cache.getAll(), isEmpty);
      const pause = 60000; // 2,5 giây ở 24 kHz
      for (var i = 0; i < 4; i++) {
        expect(samples(mixed, i), samples(slower, i));
      }
      final (timeline, wav) = mixed;
      expect(timeline.sentences.first.startSample, pause);
      expect(
        timeline.sentences[2].startSample - timeline.sentences[1].endSample,
        pause,
      );
      expect(timeline.sampleCount - timeline.sentences.last.endSample, pause);
      expect(wav, hasLength(44 + timeline.sampleCount * 2));
      await waitUntil(
        tester,
        () => find.text('Chỉ cần ghép lại').evaluate().isEmpty,
        () => 'bài vẫn báo cần ghép lại',
      );

      final created = await read(tester, projectRepositoryProvider).create(
        title: 'New',
        type: ProjectType.passage,
        accent: ProjectAccent.uk,
      );
      expect(
        created.settings,
        const LessonSettings(turnPauseMs: 2500, edgePauseMs: 2500),
      );
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
