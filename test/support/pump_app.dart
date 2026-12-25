import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/app.dart';
import 'package:listening_studio/app/flavor.dart';
import 'package:listening_studio/app/theme/app_theme.dart';
import 'package:listening_studio/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'test_database.dart';

/// Mở cả app với theme, router và l10n thật, DB trong bộ nhớ.
Future<void> pumpApp(
  WidgetTester tester, {
  Flavor flavor = Flavor.prod,
  List<Override>? databaseOverrides,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        flavorProvider.overrideWithValue(flavor),
        ...databaseOverrides ?? testDatabaseOverrides(),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Mở một widget dùng chung với theme và l10n thật.
Future<void> pumpWithTheme(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

/// Đổi khổ màn hình (dp) và cỡ chữ hệ thống cho một test.
void setScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
