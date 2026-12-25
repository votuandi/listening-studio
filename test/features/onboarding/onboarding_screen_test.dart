import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/pump_app.dart';

const _firstTitle = 'Tạo bài nghe tiếng Anh trong 1 phút';
const _secondTitle = 'Đúng cấu trúc đề thi của bạn';
const _packTitle = 'Chọn gói giọng đọc';
const _libraryTitle = 'Thư viện bài nghe';

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.text('Tiếp tục'));
  await tester.pumpAndSettle();
}

void main() {
  group('màn mở đầu', () {
    for (final (status, postponed, title) in [
      (const VoicePackMissing(), false, _firstTitle),
      (const VoicePackMissing(), true, _libraryTitle),
      (const VoicePackReady(), false, _libraryTitle),
      (const VoicePackReady(), true, _libraryTitle),
      // Đã có gói Chuẩn, đang tải thêm gói Nhẹ hoặc bản mới.
      (const VoicePackQueued(VoicePack.light), false, _libraryTitle),
    ]) {
      testWidgets('${status.runtimeType}, đã bấm Để sau: $postponed', (
        tester,
      ) async {
        await pumpApp(
          tester,
          preferences: FakeUiPreferences(voicePackPostponed: postponed),
          downloads: FakeVoicePackDownloads(status, {
            if (status is! VoicePackMissing) VoicePack.standard,
          }),
        );
        expect(find.text(title), findsOneWidget);
      });
    }

    testWidgets('bấm Để sau rồi mở lại app thì không hiện nữa', (tester) async {
      final preferences = FakeUiPreferences();
      await pumpApp(tester, preferences: preferences);
      await _next(tester);
      await _next(tester);
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(find.text(_libraryTitle), findsOneWidget);

      await pumpApp(tester, preferences: preferences);
      expect(find.text(_libraryTitle), findsOneWidget);
      expect(find.text(_firstTitle), findsNothing);
    });

    testWidgets('thoát giữa chừng thì lần sau vẫn hiện', (tester) async {
      final preferences = FakeUiPreferences();
      await pumpApp(tester, preferences: preferences);
      await _next(tester);

      await pumpApp(tester, preferences: preferences);
      expect(find.text(_firstTitle), findsOneWidget);
    });
  });

  testWidgets('Tiếp tục hai lần tới màn chọn gói, Back quay lại từng bước', (
    tester,
  ) async {
    await pumpApp(tester, preferences: FakeUiPreferences());
    expect(find.bySemanticsLabel('Bước 1 trên 3'), findsOneWidget);

    await _next(tester);
    expect(find.text(_secondTitle), findsOneWidget);
    expect(find.bySemanticsLabel('Bước 2 trên 3'), findsOneWidget);

    await _next(tester);
    expect(find.text(_packTitle), findsOneWidget);
    expect(
      find.text('Bước 3/3 · có thể đổi sau trong Cài đặt'),
      findsOneWidget,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_secondTitle), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_firstTitle), findsOneWidget);
  });

  testWidgets('Bỏ qua tới thẳng màn chọn gói', (tester) async {
    await pumpApp(tester, preferences: FakeUiPreferences());
    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();
    expect(find.text(_packTitle), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('màn hẹp, chữ gấp đôi, nền ${brightness.name}: không tràn', (
      tester,
    ) async {
      setScreen(tester, const Size(320, 640), textScale: 2);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester, preferences: FakeUiPreferences());

      for (final title in [_firstTitle, _secondTitle]) {
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: title);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await _next(tester);
      }
    });
  }
}
