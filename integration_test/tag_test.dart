import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/audio/sentence_audio.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Các quãng im lặng từ 200 ms ở giữa [samples], tính bằng mili giây.
List<int> _gaps(Float32List samples) {
  const window = 240; // 10 ms
  final peak = samples.fold<double>(0, (peak, s) => max(peak, s.abs()));
  final gaps = <int>[];
  var quiet = 0;
  var isStarted = false;
  for (var i = 0; i + window <= samples.length; i += window) {
    var sum = 0.0;
    for (var j = i; j < i + window; j++) {
      sum += samples[j] * samples[j];
    }
    if (sqrt(sum / window) < peak * 0.02) {
      quiet += 10;
      continue;
    }
    if (isStarted && quiet >= 200) gaps.add(quiet);
    quiet = 0;
    isStarted = true;
  }
  return gaps;
}

/// Tag inline trên bàn phím và model thật.
void main() {
  initIntegrationTest();

  T read<T>(WidgetTester tester, ProviderListenable<T> provider) =>
      ProviderScope.containerOf(tester.element(find.byType(App)))
          .read(provider);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.ensureVisible(finder.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder.last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
  }

  final body = find.byType(EditableText).last;
  TextEditingController controller(WidgetTester tester) =>
      tester.widget<EditableText>(body).controller;

  testWidgets(
    'gõ và bọc tag, nghe đánh vần cách nhau 0,3 giây, tạo bài có khoảng nghỉ '
    'thật, sửa số giây thì không đọc lại',
    (tester) async {
      final models = await openStore();
      await installPack(models, VoicePack.standard);
      final resolve = installedPackBackends(() async => models);
      var synthesized = 0;
      await openApp(
        tester,
        downloads: const StaticDownloads({VoicePack.standard}),
        ttsBackends: (voiceId) {
          synthesized++;
          return resolve(voiceId);
        },
      );
      final cache = await read(tester, audioCacheStoreProvider.future);
      await cache.clear();
      addTearDown(() {
        if (cache.directory.existsSync()) {
          cache.directory.deleteSync(recursive: true);
        }
      });
      final project = await read(
        tester,
        segmentRepositoryProvider,
      ).createPassage(title: 'Names', accent: ProjectAccent.uk, text: '');
      await tap(tester, find.text('Names'));
      await waitFor(tester, find.text('Người đọc: Emma'));

      // Chọn chữ rồi bấm nút thì tag bọc quanh chữ đó.
      await tester.showKeyboard(body);
      await tester.enterText(body, 'My surname is WALLACE. Thank you.');
      controller(tester).selection = const TextSelection(
        baseOffset: 14,
        extentOffset: 21,
      );
      await tap(tester, find.widgetWithText(ActionChip, 'Đánh vần'));
      const spelled = 'My surname is {spell:WALLACE}. Thank you.';
      expect(controller(tester).text, spelled);

      // Tag thiếu ngoặc: nút Tạo âm thanh báo lỗi và đưa con trỏ tới đó.
      await tester.enterText(body, '$spelled [pause 3');
      await tester.pump(const Duration(milliseconds: 300));
      controller(tester).selection = const TextSelection.collapsed(offset: 0);
      await tap(tester, find.text('Có 1 lỗi tag – xem'));
      await waitFor(
        tester,
        find.text('Tag thiếu dấu ] ở cuối, ví dụ [pause 3]'),
      );
      await tester.enterText(body, '$spelled [pause 3] Bye.');
      await waitFor(tester, find.text('Đã tự lưu'));

      // Nghe thử câu đánh vần.
      await tap(tester, find.byTooltip('Lựa chọn khác'));
      await tap(tester, find.text('Xem trước dạng câu'));
      final play = find.byTooltip('Nghe câu 1');
      await tap(tester, play);
      final player = read(tester, pcmPlayerProvider);
      await waitUntil(
        tester,
        () => player.isPlaying,
        () => 'không phát',
        timeout: const Duration(minutes: 1),
      );
      await waitFor(tester, play);
      // "My surname is", W, A, double L, C, E; chữ A thứ hai lấy từ cache.
      expect(synthesized, 6);

      // AC4: đo trên đúng âm thanh vừa nghe.
      final heard = await read(tester, sentenceAudioProvider).load(
        readSentence('My surname is {spell:WALLACE}.', accent: Accent.uk),
        voice: findTtsVoice('bf_emma')!,
        speed: normalSpeed,
      );
      expect(synthesized, 6, reason: 'lấy từ cache');
      final gaps = _gaps(heard.samples);
      debugPrint('spell_gaps_ms: $gaps');
      expect(gaps, hasLength(6));
      expect(gaps, everyElement(inInclusiveRange(280, 400)));
      // Đọc chậm hay nhanh nhất thì nhịp vẫn là 0,3 giây.
      for (final speed in [70, 120]) {
        final audio = await read(tester, sentenceAudioProvider).load(
          readSentence('{spell:WALLACE}', accent: Accent.uk),
          voice: findTtsVoice('bf_emma')!,
          speed: speed,
        );
        final gaps = _gaps(audio.samples);
        debugPrint('spell_gaps_ms $speed%: $gaps');
        expect(gaps, hasLength(5));
        expect(gaps, everyElement(inInclusiveRange(280, 400)));
      }
      synthesized = 6;

      // Tạo cả bài: tag thành im lặng thật, transcript dễ đọc.
      await tap(tester, find.byType(BackButton));
      await tester.pump(const Duration(milliseconds: 600));
      Future<(List<(String, int)>, int)> create() async {
        await tap(tester, find.text('Tạo âm thanh'));
        await waitFor(tester, find.text('TRANSCRIPT'));
        // Tạo xong thì tự phát. Rời màn khi trình phát còn đang nạp làm
        // just_audio ném lỗi ngắt.
        await tap(tester, find.byTooltip('Tạm dừng'));
        await waitFor(tester, find.byTooltip('Phát'));
        final row = (await read(
          tester,
          projectAudioRepositoryProvider,
        ).find(project.id))!;
        final store = await read(tester, projectAudioStoreProvider.future);
        final timeline = (await store.readTimeline(row.directory))!;
        final wav = ByteData.sublistView(
          File(store.wavPath(row.directory)).readAsBytesSync(),
        );
        expect(wav.lengthInBytes, 44 + timeline.sampleCount * 2);
        final sentences = <(String, int)>[];
        var end = 0;
        for (final sentence in timeline.sentences) {
          for (var i = end; i < sentence.startSample; i++) {
            if (wav.getInt16(44 + i * 2, Endian.little) != 0) {
              fail('có tiếng trong khoảng nghỉ trước ${sentence.text}');
            }
          }
          sentences.add((sentence.text, sentence.startSample - end));
          end = sentence.endSample;
        }
        return (sentences, synthesized);
      }

      final (first, readFirst) = await create();
      expect(first, [
        ('My surname is W-A-L-L-A-C-E.', 0),
        ('Thank you.', 9600),
        ('Bye.', 3 * 24000),
      ]);
      expect(readFirst, 8);
      expect(find.textContaining('W-A-L-L-A-C-E'), findsWidgets);
      expect(find.textContaining('{spell'), findsNothing);

      // Đổi số giây: không câu nào phải đọc lại.
      await tap(tester, find.byType(BackButton));
      await tester.pump(const Duration(milliseconds: 600));
      await waitFor(tester, find.text('Tạo âm thanh'));
      // `enterText` không mở lại bàn phím cho ô nó vừa gõ, nên chạm trước.
      await tap(tester, body);
      const edited = '$spelled [pause 5] Bye.';
      await tester.enterText(body, edited);
      await waitFor(tester, find.text('Đang lưu…'));
      await waitFor(tester, find.text('Đã tự lưu'));
      expect(controller(tester).text, edited);
      final (second, readSecond) = await create();
      expect(second.last, ('Bye.', 5 * 24000));
      expect(readSecond, 8);
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
