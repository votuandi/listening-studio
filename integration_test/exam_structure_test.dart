import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audio_mix/audio_mix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Cấu trúc bài thi với model thật, tệp thật.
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
    'beep, câu dẫn, thời gian đọc câu hỏi, bài hai lần: mỗi câu chỉ đọc một '
    'lần; đổi số lần phát thì ghép lại, không cần câu nào trong cache',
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
      for (final (name, line) in [
        ('Receptionist', 'Good morning. How can I help you?'),
        ('Guest', "I'd like a double room, please."),
      ]) {
        final character = await read(
          tester,
          characterRepositoryProvider,
        ).create(projectId: project.id, name: name);
        await read(tester, segmentRepositoryProvider).create(
          projectId: project.id,
          characterId: character.id,
          content: line,
        );
      }
      final cache = read(tester, audioCacheRepositoryProvider);
      final audios = read(tester, projectAudioRepositoryProvider);
      final store = await read(tester, projectAudioStoreProvider.future);

      /// Tạo xong thì tự mở trình phát; dừng rồi quay về màn soạn.
      Future<(Timeline, Int16List)> create(int plays) async {
        await tap(tester, find.text('Tạo âm thanh'));
        await waitFor(tester, find.text('TRANSCRIPT'));
        for (var play = 1; play <= plays; play++) {
          expect(find.text('Lần $play'), findsOneWidget);
        }
        expect(
          find.textContaining("I'd like a double room", findRichText: true),
          findsOneWidget,
        );
        await tap(tester, find.byTooltip('Tạm dừng'));
        await tap(tester, find.byType(BackButton));
        await waitFor(tester, find.byTooltip('Cài đặt bài nghe'));
        final row = (await audios.find(project.id))!;
        final timeline = (await store.readTimeline(row.directory))!;
        final wav = File(store.wavPath(row.directory)).readAsBytesSync();
        expect(wav, hasLength(44 + timeline.sampleCount * 2));
        return (timeline, Int16List.sublistView(wav, 44));
      }

      Int16List samples((Timeline, Int16List) audio, TimelineSentence s) =>
          Int16List.sublistView(audio.$2, s.startSample, s.endSample);

      double level(Int16List samples) {
        final power = samples.fold(0.0, (sum, s) => sum + s * s);
        return 10 * log(power / samples.length / (32768 * 32768)) / ln10;
      }

      await tap(tester, find.text('Hotel booking'));
      await tap(tester, find.byTooltip('Cài đặt bài nghe'));
      await tap(tester, find.text('Cấu trúc bài thi'));
      // Chạm giữa thanh là 60 giây.
      await tap(tester, find.byType(Slider).at(4));
      await waitFor(
        tester,
        find.text('You now have 60 seconds to look at the questions.'),
      );
      await tap(tester, find.text('Áp dụng'));

      final twice = await create(2);
      final (timeline, wav) = twice;
      expect(
        [for (final s in timeline.sentences) (s.part.name, s.play)],
        [
          ('intro', 1), ('question', 1), //
          ('body', 1), ('body', 1), ('body', 1),
          ('again', 2), ('body', 2), ('body', 2), ('body', 2),
        ],
      );
      // Ba câu dẫn và ba câu của bài, không có câu nào đọc hai lần.
      expect(await cache.getAll(), hasLength(6));
      final [first, silence, last] = timeline.sounds;
      expect(first.startSample, 0);
      expect(last.endSample, timeline.sampleCount);
      expect(silence.endSample - silence.startSample, 60 * 24000);
      expect(silence.startSample, timeline.sentences[1].endSample);
      expect(silence.endSample, timeline.sentences[2].startSample);
      expect(
        Int16List.sublistView(wav, silence.startSample, silence.endSample),
        everyElement(0),
      );
      for (var i = 2; i < 5; i++) {
        final sentences = timeline.sentences;
        expect(samples(twice, sentences[i + 4]), samples(twice, sentences[i]));
      }
      final speech = level(samples(twice, timeline.sentences[4]));
      final beep = level(
        Int16List.sublistView(wav, first.startSample, first.endSample),
      );
      debugPrint(
        'beep ${beep.toStringAsFixed(1)} dBFS, '
        'speech ${speech.toStringAsFixed(1)} dBFS',
      );
      expect((beep - speech).abs(), lessThan(9));

      // Không còn câu nào trong cache mà vẫn thêm được lần phát.
      await cache.deleteAll();
      await tap(tester, find.byTooltip('Cài đặt bài nghe'));
      await tap(tester, find.byTooltip('Thêm một lần phát'));
      await waitFor(tester, find.text('Chỉ cần ghép lại, không phải đọc lại'));
      await tap(tester, find.text('Áp dụng'));
      final thrice = await create(3);
      expect(await cache.getAll(), isEmpty);
      expect(
        thrice.$1.sentences.where((s) => s.part == LessonPart.body),
        hasLength(9),
      );
      for (final (i, sentence) in timeline.sentences.indexed) {
        expect(
          samples(thrice, thrice.$1.sentences[i]),
          samples(twice, sentence),
        );
      }

      // Sửa một câu dẫn: model chỉ đọc đúng câu đó.
      await tap(tester, find.byTooltip('Cài đặt bài nghe'));
      final again = find.widgetWithText(TextField, 'Now listen again.');
      await waitFor(tester, again);
      await tester.ensureVisible(again);
      await tester.enterText(again, 'Listen one more time.');
      await tester.pump(const Duration(milliseconds: 300));
      await tap(tester, find.text('Áp dụng'));
      final edited = await create(3);
      expect(await cache.getAll(), hasLength(1));
      expect(
        edited.$1.sentences
            .where((s) => s.part == LessonPart.again)
            .map((s) => s.text),
        ['Listen one more time.', 'Listen one more time.'],
      );
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
