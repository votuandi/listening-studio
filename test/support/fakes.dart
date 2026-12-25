import 'dart:async';

import 'package:listening_studio/app/ui_preferences.dart';
import 'package:listening_studio/core/audio/asset_player.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_transfer.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import 'model_fixtures.dart';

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

  /// Phiên bản đang cài của mọi gói.
  String version = '1';
  Map<VoicePack, int> bytes = {};
  VoicePack? _default;

  void change(VoicePackStatus value) => _changes.add(status = value);

  @override
  VoicePack? get defaultPack =>
      installed.contains(_default) ? _default : installed.firstOrNull;

  @override
  ModelPackage? installedPackage(VoicePack pack) => installed.contains(pack)
      ? ModelPackage.fromJson(
          manifestEntry(
            const [0],
            pack: pack,
            version: version,
            voices: pack.voiceCount,
          ),
        )
      : null;

  @override
  Future<Map<VoicePack, int>> sizes() async => {
    for (final pack in installed) pack: bytes[pack] ?? 0,
  };

  @override
  Future<void> setDefault(VoicePack pack) async {
    _default = pack;
    change(status);
  }

  @override
  Future<void> remove(VoicePack pack) async {
    installed.remove(pack);
    await releaseModel?.call();
    change(
      installed.isEmpty ? const VoicePackMissing() : const VoicePackReady(),
    );
  }

  @override
  Future<void> Function()? releaseModel;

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

class FakeDeviceStorage implements DeviceStorage {
  int? free;

  @override
  Future<void> excludeFromBackup(String path) async {}

  @override
  Future<int?> freeBytes(String path) async => free;
}

/// Trình tải giả: test phát diễn biến và đặt tệp đã tải.
class FakeModelTransfer implements ModelTransfer {
  final _updates = StreamController<TransferUpdate>.broadcast(sync: true);
  final started = <String>[];
  final startedOnMobile = <bool>[];
  final resumed = <String>[];
  final paused = <String>[];
  final canceled = <String>[];
  bool canResume = true;
  bool canSetMobile = true;

  /// Chặn [setAllowMobile] đến khi test hoàn tất, như lúc Android chưa áp dụng.
  Completer<void>? settingMobile;

  /// Chặn [start] và [resume] đến khi test hoàn tất, như lúc hệ thống còn đang
  /// nhận tác vụ.
  Completer<void>? launching;

  /// Tác vụ hệ thống đang giữ. Huỷ trước khi nhận xong thì không có tác dụng.
  final active = <String>{};

  /// Số tác vụ nhiều nhất từng có cùng lúc.
  int mostActive = 0;
  bool? allowMobile;
  TransferState? saved;

  void progress(double value) =>
      _updates.add(TransferProgress(started.last, value));
  void state(TransferState value) =>
      _updates.add(TransferStateChange(started.last, value));

  @override
  Stream<TransferUpdate> get updates => _updates.stream;

  @override
  Future<void> open() async {}

  @override
  Future<bool> start(
    String taskId,
    ModelPackage package, {
    required bool allowMobile,
  }) async {
    startedOnMobile.add(allowMobile);
    started.add(taskId);
    await launching?.future;
    _activate(taskId);
    return true;
  }

  void _activate(String taskId) {
    active.add(taskId);
    if (active.length > mostActive) mostActive = active.length;
  }

  @override
  Future<bool> pause(String taskId) async {
    paused.add(taskId);
    return true;
  }

  @override
  Future<bool> resume(String taskId) async {
    resumed.add(taskId);
    await launching?.future;
    if (canResume) _activate(taskId);
    return canResume;
  }

  @override
  Future<void> cancel(String taskId) async {
    canceled.add(taskId);
    active.remove(taskId);
    // Bản thật báo đã huỷ trước khi lời gọi này trả về.
    _updates.add(TransferStateChange(taskId, TransferState.canceled));
  }

  @override
  Future<TransferState?> find(String taskId) async => saved;

  @override
  Future<bool> setAllowMobile(bool allow) async {
    allowMobile = allow;
    await settingMobile?.future;
    return canSetMobile;
  }
}
