import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/data/database.dart';
import 'package:listening_studio/data/providers.dart';
import 'package:material_ui/material_ui.dart';

/// Mở app cho một integration test với DB trong bộ nhớ, hoặc với
/// [openConnection]. Gọi lần nữa là khởi động lại app: trạng thái cũ bị bỏ và
/// DB cũ đã đóng. Mặc định đã qua phần giới thiệu nên vào thẳng Thư viện.
Future<void> openApp(
  WidgetTester tester, {
  QueryExecutor Function() openConnection = NativeDatabase.memory,
  UiPreferences preferences = const _OnboardedPreferences(),
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final db = AppDatabase(openConnection());
  addTearDown(db.close);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uiPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

class _OnboardedPreferences implements UiPreferences {
  const _OnboardedPreferences();

  @override
  bool get voicePackPostponed => true;

  @override
  Future<void> postponeVoicePack() async {}
}
