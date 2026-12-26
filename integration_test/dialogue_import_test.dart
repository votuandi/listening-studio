import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../test/support/xlsx.dart';
import 'common/app.dart';
import 'common/database.dart';
import 'common/model_packs.dart';

/// Trình chọn tệp và "Mở bằng" là màn hình của hệ điều hành nên thay ở ranh
/// giới, như `import_test.dart`.
void main() {
  initIntegrationTest();

  testWidgets(
    'mở .xlsx từ app khác thành hội thoại mới, import thêm .csv có 5 tên phải '
    'gộp, mở lại app còn đủ',
    (tester) async {
      await useDatabaseFile();
      final opened = StreamController<ImportFile>();
      addTearDown(() => unawaited(opened.close()));
      final temp = await getTemporaryDirectory();

      Future<ImportFile> write(String name, List<int> bytes) async {
        final file = File('${temp.path}/dialogue_import_test_$name');
        await file.writeAsBytes(bytes);
        return ImportFile(path: file.path, name: name);
      }

      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final csv = await write(
        'them.csv',
        utf8.encode('Tom;Hi, all.\nTommy;Me too.\nAnn;Bye.\nEve;See you.'),
      );
      await openApp(
        tester,
        openConnection: openDatabaseFile,
        openedFiles: opened.stream,
        pickDialogueFile: () async => csv,
      );
      opened.add(
        await write(
          'Hotel.xlsx',
          xlsx({
            'Unit 5': xlsxRows([
              ('Nhân vật', 'Lời thoại'),
              ('Tom', 'Good morning.'),
              ('Guest', ''),
              ('guest', 'I have a booking.'),
            ]),
            'Unit 6': xlsxRows([('Bob', 'Hello.')]),
          }),
        ),
      );
      await waitFor(tester, find.text('Xem trước import'));
      await tester.pumpAndSettle();
      expect(find.text('Hotel.xlsx · Unit 5'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tap(find.text('Import 2 lượt'));
      await waitFor(tester, find.text('Good morning.'));
      expect(find.byType(DialogueBubble), findsNWidgets(2));

      // Bài có Tom, Guest; file có thêm Tommy, Ann, Eve.
      await tap(find.byTooltip('Lựa chọn khác'));
      await tap(find.text('Import Excel/CSV'));
      await tap(find.text('Chèn vào cuối'));
      await waitFor(
        tester,
        find.text('Tối đa 4 nhân vật. Đang có 5 tên, hãy gộp hoặc bỏ bớt.'),
      );
      await tap(find.widgetWithText(CheckboxListTile, 'Tom'));
      await tap(find.widgetWithText(CheckboxListTile, 'Tommy'));
      await tap(find.text('Gộp'));
      await tap(find.text('Import 4 lượt'));
      await waitFor(tester, find.text('Đã import 4 lượt'));
      expect(find.text('6 lượt'), findsOneWidget);
      expect(File(csv.path).existsSync(), isFalse);

      await closeApp(tester);
      await openApp(tester, openConnection: openDatabaseFile);
      expect(find.textContaining('Hội thoại · 4 nhân vật'), findsOneWidget);
      await tap(find.text('Hotel'));
      await waitFor(tester, find.text('6 lượt'));
      expect(find.text('Good morning.'), findsOneWidget);
      await closeApp(tester);
    },
  );
}
