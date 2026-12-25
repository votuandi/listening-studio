import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/model_store.dart';
import '../models/open_voice_pack_downloads.dart';
import 'sherpa_backend.dart';
import 'tts_backend.dart';
import 'tts_config.dart';
import 'tts_engine.dart';
import 'tts_voices.dart';

/// Đọc bằng gói giọng đã cài trong [openStore].
ResolveTtsBackend installedPackBackends(
  Future<ModelStore> Function() openStore,
) {
  Future<Uint8List>? dictionary;
  return (voiceId) async {
    final voice = findTtsVoice(voiceId);
    if (voice == null) throw const TtsVoiceUnavailableException();
    final store = await openStore();
    final package = (await store.installed())
        .where((package) => package.id == voice.pack.modelId)
        .firstOrNull;
    if (package == null) throw const TtsVoiceUnavailableException();
    return SherpaBackendSpec(
      pack: voice.pack,
      modelDir: store.directory(package).path,
      dictionary: await (dictionary ??= _loadDictionary()),
      threads: ttsThreadCount(),
    );
  };
}

Future<Uint8List> _loadDictionary() async =>
    Uint8List.sublistView(await rootBundle.load('assets/g2p/cmudict.dict.gz'));

final ttsBackendsProvider = Provider<ResolveTtsBackend>(
  (ref) => installedPackBackends(openModelStore),
);

final ttsEngineProvider = Provider<TtsEngine>((ref) {
  final engine = TtsEngine(ref.watch(ttsBackendsProvider));
  final lifecycle = AppLifecycleListener(
    onHide: engine.enterBackground,
    onShow: engine.enterForeground,
  );
  final memory = _MemoryPressureObserver(engine.handleMemoryPressure);
  WidgetsBinding.instance.addObserver(memory);
  ref.onDispose(() {
    lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(memory);
    engine.close();
  });
  return engine;
});

class _MemoryPressureObserver with WidgetsBindingObserver {
  _MemoryPressureObserver(this._onPressure);

  final VoidCallback _onPressure;

  @override
  void didHaveMemoryPressure() => _onPressure();
}
