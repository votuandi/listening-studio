import 'dart:async';

import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/audio/asset_player.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';

class FakeUiPreferences implements UiPreferences {
  FakeUiPreferences({this.voicePackPostponed = false});

  @override
  bool voicePackPostponed;

  @override
  Future<void> postponeVoicePack() async => voicePackPostponed = true;
}

class FakeNetworkMonitor implements NetworkMonitor {
  FakeNetworkMonitor(this._type);

  NetworkType _type;
  final _changes = StreamController<NetworkType>.broadcast();

  void change(NetworkType type) => _changes.add(_type = type);

  @override
  Future<NetworkType> current() async => _type;

  @override
  Stream<NetworkType> get changes => _changes.stream;
}

/// Trình phát giả: mỗi lần phát kéo dài đến khi test gọi [finish] hoặc [fail].
class FakeAssetPlayer implements AssetPlayer {
  final prepared = <String>[];
  final played = <String>[];
  bool disposed = false;
  Completer<void>? _playing;

  bool get isPlaying => _playing != null;

  @override
  Future<void> prepare(String asset) async => prepared.add(asset);

  @override
  Future<void> play(String asset) {
    finish();
    played.add(asset);
    return (_playing = Completer()).future;
  }

  void finish() {
    _playing?.complete();
    _playing = null;
  }

  void fail() {
    _playing?.completeError(Exception('hỏng'));
    _playing = null;
  }

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> dispose() async {
    finish();
    disposed = true;
  }
}

/// Đặt sẵn tình trạng gói giọng, và đổi được giữa test.
class FakeVoicePackController extends VoicePackController {
  FakeVoicePackController([this._initial = const VoicePackMissing()]);

  final VoicePackStatus _initial;

  @override
  VoicePackStatus build() => _initial;

  void change(VoicePackStatus status) => state = status;
}
