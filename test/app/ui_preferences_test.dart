import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/project.dart';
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

  test('bộ lọc giọng còn sau khi mở lại app, bỏ lọc cũng được nhớ', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    final first = await StoredUiPreferences.load();
    expect(first.voiceFilter.isEmpty, isTrue);
    await first.saveVoiceFilter(
      const VoiceFilter(accent: Accent.uk, gender: VoiceGender.male),
    );

    final second = await StoredUiPreferences.load();
    expect(second.voiceFilter.accent, Accent.uk);
    expect(second.voiceFilter.gender, VoiceGender.male);
    await second.saveVoiceFilter(const VoiceFilter(gender: VoiceGender.male));

    final third = await StoredUiPreferences.load();
    expect(third.voiceFilter.accent, isNull);
    expect(third.voiceFilter.gender, VoiceGender.male);
  });
}
