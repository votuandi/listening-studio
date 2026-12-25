import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/ui_preferences.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';

/// Bộ lọc của màn Giọng đọc, nhớ qua lần mở app sau.
class VoiceFilterController extends Notifier<VoiceFilter> {
  @override
  VoiceFilter build() => ref.watch(uiPreferencesProvider).voiceFilter;

  Future<void> set(VoiceFilter filter) {
    state = filter;
    return ref.read(uiPreferencesProvider).saveVoiceFilter(filter);
  }
}

final voiceFilterProvider =
    NotifierProvider<VoiceFilterController, VoiceFilter>(
      VoiceFilterController.new,
    );

final favoriteVoiceIdsProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(favoriteVoiceRepositoryProvider).watchAll(),
);
