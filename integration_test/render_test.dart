import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/render/render_queue.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Tạo bài bằng model thật, dịch vụ nền thật, tệp thật.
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

  Future<int> cached(WidgetTester tester) async =>
      (await read(tester, audioCacheRepositoryProvider).getAll()).length;

  testWidgets(
    'tạo hội thoại, nghe, sửa một lượt rồi tạo lại đúng câu đó; dừng giữa '
    'chừng thì giữ phần đã đọc',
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
        'Good morning. How can I help you?',
        "I'd like a room for £45.",
        'Of course.',
      ].indexed) {
        await segments.create(
          projectId: project.id,
          characterId: cast[i % 2].id,
          content: line,
        );
      }

      Future<void> create() async {
        await tap(tester, find.text('Tạo âm thanh'));
        await waitFor(tester, find.text('TRANSCRIPT'));
      }

      await tap(tester, find.text('Hotel booking'));
      await create();
      final row = (await read(
        tester,
        projectAudioRepositoryProvider,
      ).find(project.id))!;
      final store = await read(tester, projectAudioStoreProvider.future);
      final timeline = (await store.readTimeline(row.directory))!;
      expect(
        [for (final sentence in timeline.sentences) sentence.text],
        [
          'Good morning.',
          'How can I help you?',
          "I'd like a room for £45.",
          'Of course.',
        ],
      );
      final wav = ByteData.sublistView(
        File(store.wavPath(row.directory)).readAsBytesSync(),
      );
      expect(wav.getUint32(24, Endian.little), 24000);
      double loudest(int from, int to) {
        var peak = 0;
        for (var i = from; i < to; i++) {
          final sample = wav.getInt16(44 + i * 2, Endian.little).abs();
          if (sample > peak) peak = sample;
        }
        return peak / 32768;
      }

      var end = 0;
      for (final sentence in timeline.sentences) {
        // Có tiếng trong câu, im hẳn giữa hai câu.
        expect(
          loudest(sentence.startSample, sentence.endSample),
          greaterThan(0.05),
          reason: sentence.text,
        );
        expect(loudest(end, sentence.startSample), 0);
        end = sentence.endSample;
      }
      expect(end, timeline.sampleCount);
      // Tạo xong thì tự phát.
      await tap(tester, find.byTooltip('Tạm dừng'));
      await waitFor(tester, find.byTooltip('Phát'));
      expect(await cached(tester), 4);

      await tap(tester, find.byType(BackButton));
      await tap(tester, find.byType(BackButton));
      await waitFor(tester, find.text('Đã tạo'));
      final turns = await segments.getByProject(project.id);
      await segments.setContent(turns.last.id, 'Certainly.');
      await waitFor(tester, find.text('Cần tạo lại'));
      await tap(tester, find.text('Hotel booking'));
      final regenerated = <int?>{};
      final progress =
          ProviderScope.containerOf(tester.element(find.byType(App)))
              .listen(renderQueueProvider, (_, jobs) {
                if (jobs[project.id] case RenderRunning(:final progress)
                    when progress.total > 0) {
                  regenerated.add(progress.regenerated);
                }
              });
      await create();
      progress.close();
      expect(regenerated, {1});
      expect(await cached(tester), 5);

      // Dừng khi đã xong ít nhất một câu của bài dài hơn.
      await segments.setContent(
        turns.last.id,
        [for (var i = 1; i <= 12; i++) 'This is sentence number $i.'].join(' '),
      );
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Tạo âm thanh'));
      await waitUntil(
        tester,
        () => switch (read(tester, renderQueueProvider)[project.id]) {
          RenderRunning(:final progress) => progress.done >= 5,
          _ => false,
        },
        () => 'không thấy tiến độ',
        timeout: const Duration(minutes: 1),
      );
      // Nghe bản cũ trong lúc tạo: hai dịch vụ nền cùng chạy.
      final player = read(tester, lessonPlayerProvider);
      final current = (await read(
        tester,
        projectAudioRepositoryProvider,
      ).find(project.id))!;
      await player.load((
        path: store.wavPath(current.directory),
        title: 'Hotel booking',
        duration: Duration(milliseconds: current.durationMs),
      ));
      await player.play();
      await waitUntil(
        tester,
        () => player.playback.position > const Duration(milliseconds: 500),
        () => 'không nghe được khi đang tạo bài',
      );
      expect(
        read(tester, renderQueueProvider)[project.id],
        isA<RenderRunning>(),
      );
      await player.stop();
      await tester.tap(find.text('Dừng tạo'));
      await waitFor(tester, find.text('Dừng'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Dừng'));
      await waitFor(tester, find.text('Tạo âm thanh'));
      expect(read(tester, renderQueueProvider)[project.id], isNull);
      // Bản cũ còn nguyên.
      final old = (await read(
        tester,
        projectAudioRepositoryProvider,
      ).find(project.id))!;
      expect(await store.readTimeline(old.directory), isNotNull);
      final kept = await cached(tester);
      expect(kept, inInclusiveRange(6, 16));

      await create();
      // 5 câu cũ và 12 câu mới, không câu nào bị đọc thành hai bản.
      expect(await cached(tester), 17);
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
