import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/character_repository.dart';
import 'package:listening_studio/data/repositories/project_repository.dart';
import 'package:listening_studio/data/repositories/pronunciation_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/features/dictionary/fix_reading.dart';
import 'package:listening_studio/features/editor/dialogue_composer.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_preview.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

void main() {
  group('từ đang chọn', () {
    String? word(String text, String selected) {
      final start = text.indexOf(selected);
      return selectedWord(
        TextEditingValue(
          text: text,
          selection: TextSelection(
            baseOffset: start,
            extentOffset: start + selected.length,
          ),
        ),
      );
    }

    test('bỏ dấu câu, khoảng trắng và sở hữu cách ở hai đầu', () {
      expect(word('Hi Nguyen, bye', 'Nguyen,'), 'Nguyen');
      expect(word("Nguyen's car", "Nguyen's"), 'Nguyen');
      expect(word('Nguyen’s car', 'Nguyen’s '), 'Nguyen');
      expect(word('Nguyenʼs car', 'Nguyenʼs'), 'Nguyen');
      expect(word("“O'Brien’s”", "“O'Brien’s”"), "O'Brien");
      expect(word('Go to Ha  Long.', 'Ha  Long.'), 'Ha Long');
      expect(word('Go to the U.S. now', 'U.S.'), 'U.S.');
      expect(word('Hi ... you', '.'), isNull);
      expect(word('anh Nguye\u0302\u0303n', 'Nguye\u0302\u0303n'), 'Nguyễn');
    });

    test('không có gì để sửa: chưa chọn, chỉ dấu câu, chạm vào tag, quá '
        'dài', () {
      expect(word('Hi', ''), isNull);
      expect(word('Hi ... you', '...'), isNull);
      expect(word('Hi {spell:Nguyen} you', 'Nguyen'), isNull);
      expect(word('Hi [pause 2] you', 'Hi [pause 2]'), isNull);
      expect(word('One\nTwo', 'One\nTwo'), isNull);
      expect(word('a' * 500, 'a' * 500), isNull);
      expect(word('a${' ' * 5000}b', 'a${' ' * 5000}b'), isNull);
    });
  });

  group('menu chọn chữ', () {
    late AppDatabase db;
    late PronunciationRepository dictionary;
    late FakePreviewEngine engine;

    setUp(() {
      db = openTestDatabase();
      addTearDown(db.close);
      dictionary = PronunciationRepository(db);
      engine = FakePreviewEngine();
    });

    Future<void> open(WidgetTester tester, int id) async {
      setScreen(tester, const Size(390, 1000));
      await pumpApp(
        tester,
        downloads: FakeVoicePackDownloads(const VoicePackReady(), {
          VoicePack.standard,
        }),
        databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
        overrides: previewOverrides(engine, []),
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(NavigationBar)))
            .push<void>(AppRoutes.editor(id)),
      );
      await settle(tester);
    }

    /// Bấm giữ [word] trong [field] như giáo viên làm.
    Future<void> hold(WidgetTester tester, Finder field, String word) async {
      final editable = tester.state<EditableTextState>(field).renderEditable;
      final start = editable.text!.toPlainText().indexOf(word);
      final box = editable
          .getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + word.length),
          )
          .first;
      await tester.longPressAt(editable.localToGlobal(box.toRect().center));
      await settle(tester);
    }

    Finder input(String label) => find.descendant(
      of: find.ancestor(
        of: find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(label),
        ),
        matching: find.byType(MergeSemantics),
      ),
      matching: find.byType(EditableText),
    );
    String textOf(WidgetTester tester, Finder field) =>
        tester.widget<EditableText>(field).controller.text;

    testWidgets('đoạn văn: giữ "Nguyen", nhập "Win", báo số câu theo chữ vừa '
        'gõ; mở lại thì sửa mục đó', (tester) async {
      final id = await runDb(tester, () async {
        final project = await SegmentRepository(db).createPassage(
          title: 'Farm',
          accent: ProjectAccent.us,
          text: 'Hello Nguyen. Bye.',
        );
        await saveFakeAudio(db, project.id);
        return project.id;
      });
      await open(tester, id);
      final body = find.byType(EditableText).last;
      await tester.enterText(body, 'Hello Nguyen. Bye. Nguyen is late.');
      await tester.pump();
      await hold(tester, body, 'Nguyen');
      // Menu của hệ thống còn nguyên, phần tràn nằm sau nút mũi tên.
      expect(find.text('Cắt'), findsOneWidget);
      await tester.tap(find.text('Sửa cách đọc'));
      await settle(tester);

      expect(find.text('Thêm cách đọc'), findsOneWidget);
      expect(textOf(tester, input('Từ gốc')), 'Nguyen');
      await tester.enterText(input('Đọc thành'), 'Win');
      await tester.pump();
      await tester.tap(find.byTooltip('Nghe thử cách đọc'));
      await settle(tester);
      expect(engine.requests.last.text, 'Win');
      await tester.tap(find.text('Lưu'));
      await settle(tester);
      await settleUntil(
        tester,
        find.text('Đã thêm vào từ điển · 2 câu cần tạo lại'),
      );
      await settle(tester);
      expect(await runDb(tester, dictionary.getAll), [
        (word: 'Nguyen', reading: 'Win', matchCase: false),
      ]);
      expect(textOf(tester, body), 'Hello Nguyen. Bye. Nguyen is late.');

      await hold(tester, body, 'Nguyen');
      await tester.tap(find.text('Sửa cách đọc'));
      await settle(tester);
      expect(textOf(tester, input('Đọc thành')), 'Win');
      expect(find.text('Xoá khỏi từ điển'), findsOneWidget);
    });

    testWidgets('lượt thoại: ô soạn cũng có, nghe bằng giọng người nói; tag '
        'thì không', (tester) async {
      final id = await runDb(tester, () async {
        final project = await ProjectRepository(db).create(
          title: 'Hotel',
          type: ProjectType.dialogue,
          accent: ProjectAccent.uk,
        );
        for (final name in ['Anna', 'Ben']) {
          await CharacterRepository(db)
              .create(projectId: project.id, name: name);
        }
        return project.id;
      });
      await open(tester, id);
      final line = find.descendant(
        of: find.byType(DialogueComposer),
        matching: find.byType(EditableText),
      );
      await tester.enterText(line, 'Hue {spell:Nguyen}');
      await tester.pump();
      await hold(tester, line, 'Nguyen');
      expect(find.text('Sao chép'), findsOneWidget);
      expect(find.text('Sửa cách đọc'), findsNothing);
      await hold(tester, line, 'Hue');
      await tester.tap(find.text('Sửa cách đọc'));
      await settle(tester);
      await tester.enterText(input('Đọc thành'), 'Hway');
      await tester.pump();
      await tester.tap(find.byTooltip('Nghe thử cách đọc'));
      await settle(tester);
      expect(engine.requests.last.text, 'Hway');
      // Bài giọng Anh thì người nói cũng giọng Anh.
      expect(engine.requests.last.voiceId, startsWith('b'));
      expect(textOf(tester, line), 'Hue {spell:Nguyen}');
    });

    testWidgets('nghe thử và "Đọc là" ở màn xem trước theo từ điển, chữ hiện '
        'ra vẫn là chữ gốc', (tester) async {
      final id = await runDb(tester, () async {
        await dictionary.save((
          word: 'Nguyen',
          reading: 'Win',
          matchCase: false,
        ));
        final project = await SegmentRepository(db).createPassage(
          title: 'Farm',
          accent: ProjectAccent.us,
          text: 'Hello Nguyen. Bye.',
        );
        return project.id;
      });
      await open(tester, id);
      await tester.tap(find.byTooltip('Lựa chọn khác'));
      await settle(tester);
      await tester.tap(find.text('Xem trước dạng câu'));
      await settle(tester);
      expect(find.text('Hello Nguyen.'), findsOneWidget);
      expect(find.textContaining('Hello Win.'), findsOneWidget);
      await tester.tap(find.byTooltip('Nghe câu 1'));
      await settle(tester);
      expect(engine.requests.last.text, 'Hello Win.');
    });
  });
}
