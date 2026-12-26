import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/import/import_file.dart';
import 'package:listening_studio/ui/dialogue_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'common/app.dart';
import 'common/model_packs.dart';

/// Share sheet là màn hình của hệ điều hành nên thay ở ranh giới; trình chọn
/// tệp cũng vậy, như `dialogue_import_test.dart`.
void main() {
  initIntegrationTest();

  testWidgets('Tải file mẫu rồi import lại chính file đó: đủ 6 lượt', (
    tester,
  ) async {
    late File saved;
    String? sharedPath;
    await openApp(
      tester,
      shareSheet: (path, {required mimeType}) async {
        // Như app nhận tệp: chép sang nơi khác trước khi bảng đóng.
        final temp = await getTemporaryDirectory();
        saved = await File(path).copy('${temp.path}/dialogue_template_test');
        sharedPath = path;
      },
      pickDialogueFile: () async =>
          ImportFile(path: saved.path, name: 'mau-hoi-thoai.xlsx'),
    );

    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Tạo bài nghe đầu tiên'));
    await tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Hội thoại'),
      ),
    );
    await tap(find.byTooltip('Lựa chọn khác'));
    await tap(find.text('Tải file mẫu'));
    await waitUntil(
      tester,
      () => sharedPath != null && !File(sharedPath!).existsSync(),
      () => 'Chưa chia sẻ, hoặc còn tệp tạm: $sharedPath',
    );
    expect(sharedPath, endsWith('/mau-hoi-thoai.xlsx'));

    await tap(find.byTooltip('Lựa chọn khác'));
    await tap(find.text('Import Excel/CSV'));
    await waitFor(tester, find.text('mau-hoi-thoai.xlsx · Hội thoại'));
    await tap(find.text('Import 6 lượt'));
    await waitFor(tester, find.text('Đã import 6 lượt'));
    expect(find.text('6 lượt'), findsOneWidget);
    expect(find.byType(DialogueBubble), findsWidgets);
    await closeApp(tester);
  });
}
