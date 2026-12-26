import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/audio/sentence_audio.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/lesson_settings.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

void main() {
  initIntegrationTest();

  /// Số câu model đã đọc.
  var read = 0;

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(App)));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.ensureVisible(finder.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder.last);
    // Không dùng pumpAndSettle vì nút nghe có vòng xoay khi model tạo câu.
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, ModelStore store) {
    final resolve = installedPackBackends(() async => store);
    return openApp(
      tester,
      openConnection: openDatabaseFile,
      downloads: const StaticDownloads({VoicePack.standard}),
      ttsBackends: (voiceId) {
        read++;
        return resolve(voiceId);
      },
    );
  }

  Future<ModelStore> prepare(WidgetTester tester) async {
    read = 0;
    await useDatabaseFile();
    final store = await openStore();
    await installPack(store, VoicePack.standard);
    await open(tester, store);
    final cache = await container(tester).read(audioCacheStoreProvider.future);
    await cache.clear();
    addTearDown(() async {
      if (cache.directory.existsSync()) {
        cache.directory.deleteSync(recursive: true);
      }
    });
    return store;
  }

  /// Cuộn tới [button] và chờ nó đứng yên ở chỗ bấm được. Bàn phím thật hiện
  /// lên trễ và đẩy thanh soạn che mất nút.
  Future<void> showButton(WidgetTester tester, Finder button) async {
    Offset? last;
    for (var i = 0; i < 30; i++) {
      await tester.ensureVisible(button);
      await tester.pump(const Duration(milliseconds: 300));
      final now = button.hitTestable().evaluate().isEmpty
          ? null
          : tester.getCenter(button);
      if (now != null && now == last) return;
      last = now;
    }
    fail('không bấm được $button');
  }

  /// Bấm [button] rồi trả về số ms tới lúc có tiếng.
  Future<int> play(WidgetTester tester, Finder button) async {
    await waitFor(tester, button);
    await showButton(tester, button);
    final player = container(tester).read(pcmPlayerProvider);
    final watch = Stopwatch()..start();
    await tester.tap(button);
    await waitUntil(
      tester,
      () => player.isPlaying,
      () => 'không phát',
      timeout: const Duration(minutes: 1),
    );
    return watch.elapsedMilliseconds;
  }

  testWidgets(
    'hội thoại, model thật: nghe, nghe lại từ cache, sửa, mở lại app',
    (tester) async {
      final store = await prepare(tester);
      final project = await container(tester)
          .read(projectRepositoryProvider)
          .create(
            title: 'Hotel booking',
            type: ProjectType.dialogue,
            accent: ProjectAccent.uk,
          );
      for (final (name, line) in [
        ('Receptionist', 'Good morning.'),
        ('Guest', "Hi, I'd like to book a room for two nights, please."),
        ('Receptionist 2', 'Of course. May I have your name?'),
      ]) {
        final read = container(tester).read;
        final character = await read(characterRepositoryProvider)
            .create(projectId: project.id, name: name);
        await read(segmentRepositoryProvider).create(
          projectId: project.id,
          characterId: character.id,
          content: line,
        );
      }
      await tap(tester, find.text('Hotel booking'));
      final play1 = find.byTooltip('Nghe lượt 1');
      final play2 = find.byTooltip('Nghe lượt 2');
      final play3 = find.byTooltip('Nghe lượt 3');

      // Lần đầu gồm cả thời gian nạp model.
      final loadMs = await play(tester, play1);
      await waitFor(tester, play1);

      // AC1: model đã nạp, câu 11 từ chưa có trong cache.
      final firstMs = await play(tester, play2);
      expect(read, 2);
      final bubble = find.byWidgetPredicate(
        (widget) => widget is DialogueBubble && widget.isPlaying,
      );
      expect(tester.widget<DialogueBubble>(bubble).number, 2);
      await waitFor(tester, play2);

      final cachedMs = await play(tester, play2);
      expect(read, 2);
      // Chỉ để xem, máy ảo không nói lên tốc độ máy thật.
      debugPrint(
        jsonEncode({
          'preview_load_ms': loadMs,
          'preview_first_ms': firstMs,
          'preview_cached_ms': cachedMs,
        }),
      );
      expect(cachedMs, lessThan(1500));
      await waitFor(tester, play2);

      // Lượt hai câu đọc cả hai.
      await play(tester, play3);
      await waitFor(tester, play3);
      expect(read, 4);

      // Sửa rồi bấm nghe ngay thì đọc chữ mới.
      await tap(tester, find.textContaining('for two nights'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(
        find.byType(EditableText).last,
        "Hi, I'd like to book a room for three nights.",
      );
      await tester.pump();
      await play(tester, play2);
      expect(read, 5);
      expect(find.textContaining('for three nights'), findsNWidgets(2));
      await waitFor(tester, play2);

      await closeApp(tester);
      await open(tester, store);
      await tap(tester, find.text('Hotel booking'));
      await play(tester, play2);
      await tap(tester, find.byTooltip('Dừng lượt 2'));
      await play(tester, play3);
      await waitFor(tester, play3);
      expect(read, 5, reason: 'mọi câu đã có trong cache');
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );

  testWidgets(
    'đoạn văn, model thật: nghe thử chen trước bài đang tạo; rời màn thì dừng',
    (tester) async {
      await prepare(tester);
      await container(tester)
          .read(segmentRepositoryProvider)
          .createPassage(
            title: 'Farm',
            accent: ProjectAccent.uk,
            text: 'I get up at 6 a.m. every day. We have twelve cows.',
          );
      await tap(tester, find.text('Farm'));
      await waitFor(tester, find.text('Người đọc: Emma'));
      await tap(tester, find.byTooltip('Lựa chọn khác'));
      await tester.pump(const Duration(milliseconds: 500));
      await tap(tester, find.text('Xem trước dạng câu'));
      final play1 = find.byTooltip('Nghe câu 1');
      final play2 = find.byTooltip('Nghe câu 2');
      await play(tester, play1);
      await waitFor(tester, play1);

      // Bài khác đang được tạo ở nền.
      final sentences = container(tester).read(sentenceAudioProvider);
      var rendered = 0;
      final render = [
        for (final number in ['One', 'Two', 'Three', 'Four', 'Five', 'Six'])
          sentences
              .load(
                readSentence(
                  '$number people walked slowly to the old market by the river.',
                ),
                voice: findTtsVoice('bm_george')!,
                speed: normalSpeed,
                jobId: 'render',
              )
              .then((_) => rendered++),
      ];
      await waitUntil(
        tester,
        () => rendered == 1,
        () => 'bài ở nền không chạy',
        timeout: const Duration(minutes: 1),
      );
      await play(tester, play2);
      // Chỉ câu đang đọc dở lúc bấm được đọc nốt; lúc bắt đầu phát, bài ở nền
      // có thể vừa xong thêm một câu nữa.
      expect(rendered, lessThan(5));

      final player = container(tester).read(pcmPlayerProvider);
      await tester.tap(find.byType(BackButton));
      await waitUntil(
        tester,
        () => !player.isPlaying,
        () => 'vẫn phát',
        timeout: const Duration(seconds: 1),
      );
      await Future.wait(render);
      expect(rendered, 6);
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
