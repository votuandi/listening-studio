import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/lesson_player.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:material_ui/material_ui.dart';

import 'common/app.dart';
import 'common/lesson.dart';
import 'common/model_packs.dart';

/// Trình phát thật của máy với tệp WAV thật, không cần model.
void main() {
  initIntegrationTest();

  testWidgets('nghe từ Thư viện, nhảy câu, đổi tốc độ, nghe thử chen vào, nhớ '
      'chỗ dở, hết bài thì về đầu', (tester) async {
    await openApp(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    final id = await addToneLesson(
      container,
      title: 'Tone lesson',
      count: 12,
      sentence: const Duration(seconds: 2),
    );
    final player = container.read(lessonPlayerProvider);
    LessonPlayback now() => player.playback;
    final play = find.byTooltip('Phát');
    final pause = find.byTooltip('Tạm dừng');
    Finder line(int n) => find.textContaining('Line $n.', findRichText: true);
    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await tester.pump();
    }

    Future<int?> saved() async =>
        (await container.read(projectAudioRepositoryProvider).find(id))
            ?.positionMs;

    await tap(find.byTooltip('Nghe Tone lesson'));
    await waitFor(tester, pause);
    await waitUntil(
      tester,
      () => now().position > const Duration(milliseconds: 300),
      () => 'không phát: $now',
    );

    // Đang dừng thì nhảy vẫn dừng, đúng đầu câu theo timeline.
    await tap(pause);
    await waitFor(tester, play);
    await tap(line(9));
    const ninth = Duration(milliseconds: 8 * 2400);
    await waitUntil(
      tester,
      () => now().position == ninth,
      () => 'không nhảy tới câu 9: ${now().position}',
    );
    expect(now().isPlaying, isFalse);

    // 0,75x: đồng hồ của trình phát chạy chậm hơn đồng hồ thật.
    await tap(find.text('1.0x'));
    await tap(find.text('0.75x'));
    await tester.pump(const Duration(milliseconds: 300));
    await tap(play);
    await waitUntil(
      tester,
      () => now().position > ninth + const Duration(milliseconds: 500),
      () => 'không phát tiếp',
    );
    final from = now().position;
    final watch = Stopwatch()..start();
    await waitUntil(
      tester,
      () => watch.elapsed > const Duration(seconds: 2),
      () => '',
    );
    final rate =
        (now().position - from).inMicroseconds / watch.elapsedMicroseconds;
    expect(rate, closeTo(0.75, 0.06));

    // Nghe thử câu và bài nghe không kêu chồng nhau.
    final preview = container.listen(pcmPlayerProvider, (_, _) {});
    await preview.read().play(PcmAudio(Float32List(24000)));
    await waitFor(tester, play);
    expect(now().isPlaying, isFalse);
    await tap(play);
    await waitFor(tester, pause);
    preview.close();

    // Rời màn rồi mở lại: đúng chỗ dở.
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    expect(now().track, isNull);
    final left = await saved();
    expect(left, greaterThan(ninth.inMilliseconds));
    await waitUntil(
      tester,
      () => find.byType(BackButton).evaluate().isEmpty,
      () => 'màn nghe không đóng',
    );
    await tap(find.byTooltip('Nghe Tone lesson'));
    await waitFor(tester, pause);
    expect(now().position.inMilliseconds, greaterThanOrEqualTo(left!));

    // Hết bài: đứng ở cuối, lần sau từ đầu.
    await tap(line(12));
    await waitUntil(tester, () => now().isFinished, () => 'không hết bài');
    await waitFor(tester, play);
    await tester.pump(const Duration(milliseconds: 100));
    expect(await saved(), 0);
    await tap(play);
    await waitUntil(
      tester,
      () => now().isPlaying && now().position < const Duration(seconds: 2),
      () => 'không phát lại từ đầu: ${now().position}',
    );
    await player.stop();
    await closeApp(tester);
  });
}
