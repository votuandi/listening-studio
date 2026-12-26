import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:listening_studio/app/router.dart';
import 'package:listening_studio/core/device/share_sheet.dart';
import 'package:listening_studio/core/import/dictionary_csv.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_backend.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:listening_studio/data/repositories/pronunciation_repository.dart';
import 'package:listening_studio/data/repositories/segment_repository.dart';
import 'package:listening_studio/domain/project.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:listening_studio/ui/app_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' show ReadingRule;

import '../../support/fake_preview.dart';
import '../../support/fakes.dart';
import '../../support/layout_checks.dart';
import '../../support/patience.dart';
import '../../support/pump_app.dart';
import '../../support/test_database.dart';

ReadingRule _rule(String word, String reading, {bool matchCase = false}) =>
    (word: word, reading: reading, matchCase: matchCase);

void main() {
  late AppDatabase db;
  late PronunciationRepository dictionary;
  late FakePreviewEngine engine;
  late List<FakePcmPlayer> players;
  ImportFile? picked;
  String? shared;
  late int shares;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
    dictionary = PronunciationRepository(db);
    engine = FakePreviewEngine();
    players = [];
    picked = null;
    shared = null;
    shares = 0;
  });

  Future<void> add(WidgetTester tester, List<ReadingRule> rules) =>
      runDb(tester, () => dictionary.import(rules, overwrite: true));

  Future<List<ReadingRule>> saved(WidgetTester tester) =>
      runDb(tester, dictionary.getAll);

  /// Bài đã có âm thanh.
  Future<void> addLesson(WidgetTester tester, String text) =>
      runDb(tester, () async {
        final project = await SegmentRepository(db)
            .createPassage(title: 'Farm', accent: ProjectAccent.us, text: text);
        await saveFakeAudio(db, project.id);
      });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool hasPack = true,
  }) async {
    setScreen(tester, size, textScale: textScale);
    await pumpApp(
      tester,
      downloads: hasPack
          ? FakeVoicePackDownloads(const VoicePackReady(), {VoicePack.standard})
          : null,
      databaseOverrides: [appDatabaseProvider.overrideWithValue(db)],
      overrides: [
        ...previewOverrides(engine, players),
        pickDictionaryFileProvider.overrideWithValue(() async => picked),
        shareSheetProvider.overrideWithValue((path, {required mimeType}) async {
          shares++;
          expect(path, endsWith('/$dictionaryCsvName'));
          // `readAsString` tự bỏ BOM.
          final bytes = File(path).readAsBytesSync();
          expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
          shared = utf8.decode(bytes);
        }),
      ],
    );
    unawaited(
      GoRouter.of(tester.element(find.byType(NavigationBar)))
          .push<void>(AppRoutes.dictionary),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(EditableText),
  );
  AppButton button(WidgetTester tester, String label) =>
      tester.widget(find.widgetWithText(AppButton, label));

  /// Tệp .csv mà lần import kế tiếp sẽ chọn.
  void pick(String content) {
    final directory = Directory.systemTemp.createTempSync('ls_dictionary_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/a.csv')
      ..writeAsBytesSync(utf8.encode(content));
    picked = ImportFile(path: file.path, name: 'a.csv');
  }

  Future<void> import(WidgetTester tester) async {
    await tap(tester, find.byTooltip('Import / Export CSV'));
    await tester.tap(find.text('Import từ file CSV'));
    await tester.pump();
  }

  testWidgets('mở từ Cài đặt, trống thì mời thêm; thêm một từ', (tester) async {
    await addLesson(tester, 'Nguyen is here. Hi Nguyen. Bye.');
    await open(tester);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Cài đặt'));
    await tap(tester, find.text('Từ điển phát âm'));
    expect(find.text('Chưa có từ nào'), findsOneWidget);

    await tap(tester, find.text('Thêm từ'));
    expect(button(tester, 'Lưu').onPressed, isNull);
    await tester.enterText(field('Từ gốc'), ' Nguyen ');
    await tester.enterText(field('Đọc thành'), 'Win');
    await tester.pump();
    await tap(tester, find.text('Lưu'));
    await settleUntil(
      tester,
      find.text('Đã thêm vào từ điển · 2 câu cần tạo lại'),
    );
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(await saved(tester), [_rule('Nguyen', 'Win')]);
    expect(find.text('Nguyen'), findsOneWidget);
    expect(find.text('Win'), findsOneWidget);
  });

  testWidgets('sửa, xoá có hỏi lại; trùng từ gốc và chữ không dùng được thì '
      'báo, không lưu được', (tester) async {
    await add(tester, [_rule('Hue', 'Hway'), _rule('Tet', 'Tet holiday')]);
    await open(tester);
    await tap(tester, find.byTooltip('Sửa Tet'));
    await tester.enterText(field('Từ gốc'), 'HUE');
    await tester.pump();
    expect(find.text('Từ này đã có trong từ điển: Hue → Hway'), findsOneWidget);
    expect(button(tester, 'Lưu').onPressed, isNull);
    await tester.enterText(field('Từ gốc'), '{Tet}');
    await tester.pump();
    expect(find.textContaining('không có ngoặc vuông'), findsOneWidget);
    expect(button(tester, 'Lưu').onPressed, isNull);

    await tester.enterText(field('Từ gốc'), 'TET');
    await tester.pump();
    await tap(tester, find.byType(Switch));
    await tap(tester, find.text('Lưu'));
    expect(find.text('Đã sửa cách đọc'), findsOneWidget);
    expect(
      await saved(tester),
      unorderedEquals([
        _rule('Hue', 'Hway'),
        _rule('TET', 'Tet holiday', matchCase: true),
      ]),
    );
    expect(find.text('Phân biệt hoa thường'), findsOneWidget);

    await tap(tester, find.byTooltip('Sửa Hue'));
    await tap(tester, find.text('Xoá khỏi từ điển'));
    await tap(tester, find.text('Huỷ').last);
    expect(await saved(tester), hasLength(2));
    await tap(tester, find.text('Xoá khỏi từ điển'));
    await tap(tester, find.text('Xoá'));
    expect(find.text('Đã xoá khỏi từ điển'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Hue'), findsNothing);
  });

  testWidgets('▶ đọc đúng cách đọc, không thay tiếp; đang gõ thì nghe chữ đang '
      'gõ', (tester) async {
    await add(tester, [
      _rule('Ha Long', 'Ha Long Bay'),
      _rule('IELTS', 'eye-elts'),
    ]);
    await open(tester);
    await tap(tester, find.byTooltip('Nghe cách đọc của Ha Long'));
    expect(engine.requests.last.text, 'Ha Long Bay');
    engine.finish(null, ['Ha']);
    await settle(tester);
    expect(players.last.played, 1);
    expect(find.textContaining('Từ lạ'), findsNothing);
    await tap(tester, find.byTooltip('Dừng nghe Ha Long'));

    await tap(tester, find.byTooltip('Sửa IELTS'));
    await tester.enterText(field('Đọc thành'), 'I L 7');
    await tester.pump();
    await tap(tester, find.byTooltip('Nghe thử cách đọc'));
    expect(engine.requests.last.text, 'I L seven');
    engine.fail(const TtsNothingToReadException());
    await settle(tester);
    // Lỗi hiện ngay trong hộp thoại, không bị nó che.
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.liveRegion ?? false),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('chưa có gói giọng thì ▶ báo', (tester) async {
    await add(tester, [_rule('Hue', 'Hway')]);
    await open(tester, hasPack: false);
    await tap(tester, find.byTooltip('Nghe cách đọc của Hue'));
    expect(find.textContaining('Chưa có giọng đọc'), findsOneWidget);
    expect(engine.requests, isEmpty);
  });

  testWidgets('tìm theo từ gốc và cách đọc, xếp theo bảng chữ cái Việt', (
    tester,
  ) async {
    await add(tester, [
      _rule('Đà Nẵng', 'Da Nang'),
      _rule('zebra', 'zee'),
      _rule('Ăn', 'an'),
      _rule('Dung', 'Yung'),
    ]);
    await open(tester);
    final tops = [
      for (final word in ['Ăn', 'Dung', 'Đà Nẵng', 'zebra'])
        tester.getTopLeft(find.text(word)).dy,
    ];
    expect(tops, [...tops]..sort());
    await tester.enterText(find.byType(EditableText), 'ZE');
    await settle(tester);
    expect(find.text('zebra'), findsOneWidget);
    expect(find.text('Dung'), findsNothing);
    await tester.enterText(find.byType(EditableText), 'qq');
    await settle(tester);
    expect(find.text('Không tìm thấy từ nào'), findsOneWidget);
    await tap(tester, find.byTooltip('Xoá từ khoá'));
    expect(find.text('Dung'), findsOneWidget);
  });

  testWidgets('import: hỏi khi trùng, báo số dòng hỏng, giữ hay ghi đè', (
    tester,
  ) async {
    await add(tester, [_rule('Hue', 'Hway')]);
    await addLesson(tester, 'Hue. Tet.');
    await open(tester);
    const csv = 'Từ gốc,Đọc thành\nhue,Hoo\nTet,Tet holiday\nx,\n';
    pick(csv);
    await import(tester);
    await settleUntil(tester, find.text('Import 2 từ?'));
    expect(
      find.textContaining('1 từ đã có trong từ điển với cách đọc khác.'),
      findsOneWidget,
    );
    expect(find.textContaining('không dùng được: 4.'), findsOneWidget);
    await tap(tester, find.text('Giữ cách đọc đang có'));
    await settleUntil(tester, find.text('Đã import 1 từ · 1 câu cần tạo lại'));
    expect(
      await saved(tester),
      unorderedEquals([_rule('Hue', 'Hway'), _rule('Tet', 'Tet holiday')]),
    );

    pick(csv);
    await import(tester);
    await settleUntil(tester, find.text('Import 2 từ?'));
    await tap(tester, find.text('Ghi đè bằng file'));
    await settleUntil(tester, find.text('Hoo'));

    // Không trùng, không hỏng thì vào thẳng.
    pick('Lan,Lahn\n');
    await import(tester);
    await settleUntil(tester, find.text('Đã import 1 từ'));
    expect(await saved(tester), hasLength(3));

    // Nhập lại đúng những gì đang có thì không báo là đã import.
    pick('Lan,Lahn\n');
    await import(tester);
    await settleUntil(
      tester,
      find.text('Mọi từ trong file đã có sẵn trong từ điển'),
    );

    pick('word,reading\nLan,"Lahn\nBinh,Bing\n');
    await import(tester);
    await settleUntil(tester, find.text('Import 1 từ?'));
    expect(find.textContaining('không dùng được: 2.'), findsOneWidget);
    await tap(tester, find.text('Huỷ'));

    pick([for (var i = 0; i < 4998; i++) 'w$i,x\n'].join());
    await import(tester);
    await settleUntil(tester, find.text('File có quá nhiều từ'));
    expect(find.textContaining('thành 5.001 từ'), findsOneWidget);
    await tap(tester, find.text('Đóng'));
    expect(await saved(tester), hasLength(3));

    pick('Lan\n');
    await import(tester);
    await settleUntil(tester, find.text('File không có từ nào dùng được'));
    expect(await saved(tester), hasLength(3));
  });

  testWidgets('export mở share sheet với tệp .csv có BOM; trống thì không '
      'export được', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Import / Export CSV'));
    final export = find.widgetWithText(MenuItemButton, 'Export ra file CSV');
    expect(tester.widget<MenuItemButton>(export).onPressed, isNull);
    await tap(tester, find.byTooltip('Import / Export CSV'));
    await add(tester, [_rule('Huế', 'Hway')]);
    await settle(tester);
    await tap(tester, find.byTooltip('Import / Export CSV'));
    await tester.tap(export);
    final patience = Patience();
    while (shares == 0 && !patience.isOver) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(shared, 'Từ gốc,Đọc thành,Phân biệt hoa thường\r\nHuế,Hway,\r\n');
  });

  testWidgets('màn nhỏ, chữ to: danh sách và hộp thoại không tràn', (
    tester,
  ) async {
    await add(tester, [
      _rule('Nguyễn Thị Minh Khai', 'Nwen Tee Ming Kai', matchCase: true),
      _rule('a' * 100, 'b' * 100),
    ]);
    await open(tester, size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
    final edit = find.byTooltip('Sửa Nguyễn Thị Minh Khai');
    await tester.scrollUntilVisible(
      edit,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
    await tap(tester, edit);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
