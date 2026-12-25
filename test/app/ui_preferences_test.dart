import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('"Để sau" còn sau khi mở lại app', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    final first = await StoredUiPreferences.load();
    expect(first.voicePackPostponed, isFalse);
    await first.postponeVoicePack();
    expect(first.voicePackPostponed, isTrue);

    expect((await StoredUiPreferences.load()).voicePackPostponed, isTrue);
  });
}
