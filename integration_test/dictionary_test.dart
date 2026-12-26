import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/core/audio/audio_cache.dart';
import 'package:listening_studio/core/audio/pcm_player.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/render/project_audio_store.dart';
import 'package:listening_studio/core/tts/tts_providers.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Ba journey của US-29 với model thật. Share sheet và trình chọn tệp là màn
/// hình của hệ điều hành nên thay ở ranh giới.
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

  testWidgets(
    'giữ một từ để sửa cách đọc, nghe thử, chỉ đọc lại câu có từ đó; sửa '
    'trong Cài đặt, export rồi import lại',
    (tester) async {
      final models = await openStore();
      await installPack(models, VoicePack.standard);
      final resolve = installedPackBackends(() async => models);
      var synthesized = 0;
      File? saved;
      await openApp(
        tester,
        downloads: const StaticDownloads({VoicePack.standard}),
        ttsBackends: (voiceId) {
          synthesized++;
          return resolve(voiceId);
        },
        shareSheet: (path, {required mimeType}) async {
          final temp = await getTemporaryDirectory();
          saved = await File(path).copy('${temp.path}/dictionary_test.csv');
        },
        pickDictionaryFile: () async =>
            ImportFile(path: saved!.path, name: 'tu-dien-phat-am.csv'),
      );
      final cache = await read(tester, audioCacheStoreProvider.future);
      await cache.clear();
      addTearDown(() {
        if (cache.directory.existsSync()) {
          cache.directory.deleteSync(recursive: true);
        }
      });
      const lines = [
        'Hello Nguyen.',
        "This is Nguyen's room.",
        'NGUYEN is late.',
        'Goodbye.',
      ];
      final project = await read(tester, segmentRepositoryProvider)
          .createPassage(
            title: 'Names',
            accent: ProjectAccent.uk,
            text: lines.join(' '),
          );
      await tap(tester, find.text('Names'));
      await waitFor(tester, find.text('Người đọc: Emma'));

      Future<void> create() async {
        await tap(tester, find.text('Tạo âm thanh'));
        await waitFor(tester, find.text('TRANSCRIPT'));
        await tap(tester, find.byTooltip('Tạm dừng'));
        await waitFor(tester, find.byTooltip('Phát'));
        final row = (await read(
          tester,
          projectAudioRepositoryProvider,
        ).find(project.id))!;
        final store = await read(tester, projectAudioStoreProvider.future);
        final timeline = (await store.readTimeline(row.directory))!;
        expect([for (final s in timeline.sentences) s.text], lines);
        await tap(tester, find.byType(BackButton));
        await waitFor(tester, find.text('Tạo âm thanh'));
      }

      await create();
      expect(synthesized, 4);

      // Journey 1 và 2.
      final body = tester
          .state<EditableTextState>(find.byType(EditableText).last)
          .renderEditable;
      final word = body
          .getBoxesForSelection(
            const TextSelection(baseOffset: 6, extentOffset: 12),
          )
          .first;
      await tester.longPressAt(body.localToGlobal(word.toRect().center));
      await tap(tester, find.text('Sửa cách đọc'));
      await waitFor(tester, find.text('Đọc thành'));
      final inputs = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(EditableText),
      );
      expect(
        tester.widget<EditableText>(inputs.first).controller.text,
        'Nguyen',
      );
      await tester.enterText(inputs.last, 'Win');
      await tester.pump(const Duration(milliseconds: 300));
      await tap(tester, find.byTooltip('Nghe thử cách đọc'));
      final player = read(tester, pcmPlayerProvider);
      await waitUntil(
        tester,
        () => player.isPlaying,
        () => 'không phát',
        timeout: const Duration(minutes: 1),
      );
      expect(synthesized, 5);
      await tap(tester, find.text('Lưu'));
      await waitFor(
        tester,
        find.text('Đã thêm vào từ điển · 3 câu cần tạo lại'),
      );
      // Thông báo nằm đè lên nút Tạo âm thanh cho tới khi tự tắt.
      await waitUntil(
        tester,
        () => find.byType(SnackBar).evaluate().isEmpty,
        () => 'thông báo không tắt',
      );
      await create();
      expect(synthesized, 8, reason: 'chỉ đọc lại ba câu có Nguyen');

      // Journey 3.
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Cài đặt'));
      await tap(tester, find.text('Từ điển phát âm'));
      await waitFor(tester, find.byTooltip('Nghe cách đọc của Nguyen'));
      await tap(tester, find.byTooltip('Import / Export CSV'));
      await tap(tester, find.text('Export ra file CSV'));
      await waitUntil(tester, () => saved != null, () => 'chưa chia sẻ');
      await tap(tester, find.byTooltip('Sửa Nguyen'));
      await tap(tester, find.text('Xoá khỏi từ điển'));
      await tap(tester, find.text('Xoá'));
      await waitFor(
        tester,
        find.text('Đã xoá khỏi từ điển · 3 câu cần tạo lại'),
      );
      await waitFor(tester, find.text('Chưa có từ nào'));
      await tap(tester, find.byTooltip('Import / Export CSV'));
      await tap(tester, find.text('Import từ file CSV'));
      // Từ điển lại đúng như lúc tạo bài nên không câu nào phải đọc lại.
      await waitFor(tester, find.text('Đã import 1 từ'));
      await waitFor(tester, find.text('Win'));
      expect(saved!.existsSync(), isFalse);
      final segments = await read(
        tester,
        segmentRepositoryProvider,
      ).getByProject(project.id);
      expect([for (final s in segments) s.dictionaryStale], [false]);
      await closeApp(tester);
    },
    skip: !hasModelPacks,
  );
}
