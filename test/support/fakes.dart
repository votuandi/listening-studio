import 'dart:async';

import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/audio/asset_player.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';

class FakeUiPreferences implements UiPreferences {
  FakeUiPreferences({this.voicePackPostponed = false});

  @override
  bool voicePackPostponed;

  @override
  VoiceFilter voiceFilter = const VoiceFilter();

  @override
  Future<void> saveVoiceFilter(VoiceFilter filter) async =>
      voiceFilter = filter;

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

/// Trình tải giả: ghi lại lời gọi, tình trạng do test đặt bằng [change].
class FakeVoicePackDownloads implements VoicePackDownloads {
  FakeVoicePackDownloads([
    this.status = const VoicePackMissing(),
    Set<VoicePack>? installed,
  ]) : installed = {...?installed};

  @override
  VoicePackStatus status;

  @override
  final Set<VoicePack> installed;

  final _changes = StreamController<VoicePackStatus>.broadcast();
  final requests = <({VoicePack pack, bool allowMobile})>[];
  final calls = <String>[];

  void change(VoicePackStatus value) => _changes.add(status = value);

  @override
  Stream<VoicePackStatus> get changes => _changes.stream;

  @override
  Future<void> request(VoicePack pack, {required bool allowMobile}) async {
    requests.add((pack: pack, allowMobile: allowMobile));
    change(VoicePackQueued(pack));
  }

  @override
  Future<void> cancelRequest() async {
    calls.add('cancelRequest');
    change(const VoicePackMissing());
  }

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> retry() async => calls.add('retry');
}
