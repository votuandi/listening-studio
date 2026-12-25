import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/ui_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await StoredUiPreferences.load();
  runApp(
    ProviderScope(
      overrides: [uiPreferencesProvider.overrideWithValue(preferences)],
      child: const App(),
    ),
  );
}
