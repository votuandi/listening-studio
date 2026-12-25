import 'dart:async';
import 'dart:io';

import '../../domain/voice_pack.dart';
import '../device/network.dart';
import 'model_manifest.dart';
import 'model_store.dart';
import 'model_transfer.dart';
import 'voice_pack_status.dart';

enum _Phase {
  /// Đọc manifest, kiểm chỗ trống.
  preparing,
  waiting,
  running,
  retrying,
  installing,
  failed,
}

/// Tải, kiểm và cài gói giọng. [status] luôn được suy ra từ bước hiện tại, loại
/// mạng và yêu cầu của giáo viên, nên sự kiện đến theo thứ tự nào cũng được.
class ModelDownloadService implements VoicePackDownloads {
  ModelDownloadService({
    required this._store,
    required this._transfer,
    required this._network,
    required this._loadManifest,
  });

  final ModelStore _store;
  final ModelTransfer _transfer;
  final NetworkMonitor _network;
  final LoadModelManifest _loadManifest;

  final _changes = StreamController<VoicePackStatus>.broadcast();
  final _subscriptions = <StreamSubscription<void>>[];

  VoicePackStatus _status = const VoicePackMissing();
  List<ModelPackage> _installed = const [];
  NetworkType _networkType = NetworkType.unknown;

  DownloadRequest? _request;
  _Phase _phase = _Phase.preparing;
  Duration? _timeRemaining;
  VoicePackError? _error;
  int? _missingMb;

  /// Tăng khi bắt đầu hoặc bỏ một lần tải, để phần chờ của lần cũ tự dừng.
  int _run = 0;

  VoicePack? _default;
  Future<void> Function()? _releaseModel;

  /// Cài và xoá gói chạy lần lượt để không đụng tệp của nhau.
  Future<void> _storeWork = Future.value();

  /// Giao, tạm dừng, nối lại và huỷ tác vụ chạy lần lượt: lần tải mới chỉ được giao khi lần
  /// cũ đã huỷ và dọn xong, nên không bao giờ có hai tác vụ cùng lúc.
  Future<void> _taskWork = Future.value();

  @override
  VoicePackStatus get status => _status;

  @override
  Stream<VoicePackStatus> get changes => _changes.stream;

  @override
  Set<VoicePack> get installed => {
    for (final pack in VoicePack.values)
      if (installedPackage(pack) != null) pack,
  };

  @override
  VoicePack? get defaultPack => _default;

  @override
  ModelPackage? installedPackage(VoicePack pack) =>
      _installed.where((package) => package.id == pack.modelId).firstOrNull;

  @override
  Future<Map<VoicePack, int>> sizes() async => {
    for (final pack in VoicePack.values)
      if (installedPackage(pack) case final package?)
        pack: await _store.size(package),
  };

  @override
  set releaseModel(Future<void> Function()? release) => _releaseModel = release;

  @override
  Future<void> setDefault(VoicePack pack) async {
    if (!installed.contains(pack)) return;
    _store.writeDefault(_default = pack);
    _emit();
  }

  @override
  Future<void> remove(VoicePack pack) => _exclusive(() async {
    if (_request?.pack == pack) await _drop();
    await _store.uninstall(pack.modelId, beforeDelete: _onRetired);
  });

  /// Tệp của gói cũ còn nguyên nhưng gói không còn trong danh sách.
  Future<void> _onRetired() async {
    await _readInstalled();
    _emit();
    await _releaseModel?.call();
  }

  /// Gói mặc định giữ nguyên khi cài thêm gói; chỉ đổi khi nó không còn.
  Future<void> _readInstalled() async {
    _installed = await _store.installed();
    if (installed.contains(_default)) return;
    _store.writeDefault(_default = installed.firstOrNull);
  }

  Future<T> _inTaskOrder<T>(Future<T> Function() body) {
    final work = _taskWork.then((_) => body());
    _taskWork = work.then((_) {}, onError: (_) {});
    return work;
  }

  Future<void> _exclusive(Future<void> Function() body) {
    final work = _storeWork.then((_) => body());
    _storeWork = work.then((_) {}, onError: (_) {});
    return work;
  }

  /// Đọc những gì đã có trên máy, rồi tiếp tục lần tải dở ở phía sau.
  Future<void> open() async {
    await _store.prepare();
    await _store.clearLeftovers();
    _default = _store.readDefault();
    await _readInstalled();
    _networkType = await _network.current();
    _subscriptions
      ..add(_transfer.updates.listen(_onTransfer))
      ..add(_network.changes.listen(_onNetwork));
    _request = _store.readRequest();
    if (_request == null) await _store.clearDownloads();
    _emit();
    if (_request != null) unawaited(_restore(_run));
  }

  Future<void> close() async {
    _run++;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _changes.close();
  }

  @override
  Future<void> request(VoicePack pack, {required bool allowMobile}) async {
    if (_phase == _Phase.installing) return;
    final current = _request;
    if (current != null && current.pack == pack) {
      _save(current.copyWith(allowMobile: allowMobile, paused: false));
      if (_phase == _Phase.failed) return retry();
      // Chưa có tác vụ thì có thể đang dừng chờ mạng: bắt đầu lại với lựa chọn
      // mới, lần chuẩn bị cũ (nếu còn chạy) tự dừng.
      if (current.taskId == null) return _begin();
      if (current.paused) return _continue();
      return _applyAllowMobile(current.taskId!);
    }
    final dropped = _drop(
      next: DownloadRequest(pack, allowMobile: allowMobile),
    );
    final run = _run;
    await dropped;
    // Trong lúc chờ, giáo viên có thể đã bấm lại, huỷ, hoặc mạng vừa đổi.
    if (run == _run) await _begin();
  }

  Future<void> _applyAllowMobile(String taskId) async {
    // Màn hình đổi ngay; lệnh có khi vài giây sau mới có hiệu lực.
    _emit();
    final run = _run;
    final applied = await _applyLatestChoice(run);
    if (run != _run || applied) return;
    // Chưa chặn được dữ liệu di động thì dừng hẳn, không tải khi chưa được phép.
    if (!_request!.allowMobile) {
      await _inTaskOrder(() => _transfer.pause(taskId));
    }
    if (run == _run) _fail(VoicePackError.connection);
  }

  /// Đặt loại mạng theo lựa chọn mới nhất: giáo viên đổi ý trong lúc chờ thì đặt
  /// lại, để tác vụ không chạy qua 4G khi quyền vừa bị rút. Chỉ dùng kết quả khi
  /// [run] vẫn là lần tải hiện tại.
  Future<bool> _applyLatestChoice(int run) async {
    while (true) {
      final allowMobile = _request!.allowMobile;
      final applied = await _transfer.setAllowMobile(allowMobile);
      if (run != _run || _request!.allowMobile == allowMobile) return applied;
    }
  }

  @override
  Future<void> cancelRequest() async {
    if (_status is VoicePackDownloading || _phase == _Phase.installing) return;
    await _drop();
  }

  @override
  Future<void> pause() async {
    final request = _request;
    if (request?.taskId case final taskId? when !request!.paused) {
      final paused = await _inTaskOrder(() => _transfer.pause(taskId));
      if (!paused || _request?.taskId != taskId) return;
      _save(_request!.copyWith(paused: true));
      _emit();
    }
  }

  @override
  Future<void> resume() async {
    final request = _request;
    if (request == null || !request.paused) return;
    _save(request.copyWith(paused: false));
    await _continue();
  }

  @override
  Future<void> retry() async {
    if (_phase != _Phase.failed) return;
    await (_error == VoicePackError.connection ? _continue() : _begin());
  }

  /// Bỏ yêu cầu hiện tại cùng phần đã tải, thay bằng [next] nếu có. Trạng thái
  /// đổi ngay trong lời gọi; phần chờ chỉ là huỷ tác vụ và dọn tệp.
  Future<void> _drop({DownloadRequest? next}) {
    _run++;
    final taskId = _request?.taskId;
    _phase = _Phase.preparing;
    if (next != null) {
      _save(next);
    } else {
      _request = null;
      _store.clearRequest();
    }
    _emit();
    return _inTaskOrder(() async {
      if (taskId != null) await _transfer.cancel(taskId);
      await _store.clearDownloads();
    });
  }

  Future<void> _restore(int run) async {
    final taskId = _request?.taskId;
    if (taskId == null) return _begin();
    if (_hasArchive) return _install();
    _phase = _Phase.waiting;
    _emit();
    // Mở lại có thể phát ngay các sự kiện đã bỏ lỡ, kể cả tải xong.
    final state = await _transfer.find(taskId);
    if (run != _run || _request?.taskId != taskId) return;
    if (_phase == _Phase.installing || _request!.paused) return;
    switch (state) {
      case TransferState.waiting ||
          TransferState.running ||
          TransferState.retrying:
        return;
      case TransferState.canceled:
        await _drop();
      case TransferState.done when _hasArchive:
        await _install();
      case _:
        await _continue();
    }
  }

  bool get _hasArchive => switch (_request?.package) {
    final package? => _store.archive(package).existsSync(),
    null => false,
  };

  /// Tải lại từ đầu: đọc manifest, kiểm chỗ trống rồi giao cho [_transfer].
  Future<void> _begin() async {
    // Lần cài trước hết chỗ thì tệp vẫn còn, không cần tải lại.
    if (_hasArchive) return _install();
    final run = ++_run;
    _phase = _Phase.preparing;
    _timeRemaining = null;
    final old = _request!.taskId;
    // Bỏ mã cũ trước khi huỷ, để sự kiện huỷ không bị hiểu là giáo viên bấm Huỷ.
    _save(DownloadRequest(_request!.pack, allowMobile: _request!.allowMobile));
    _emit();
    await _inTaskOrder(() async {
      if (old != null) await _transfer.cancel(old);
    });
    if (run != _run) return;
    // Có mạng lại thì _onNetwork gọi tiếp.
    if (_wait == DownloadWait.network) return;

    final ModelPackage? package;
    try {
      package = (await _loadManifest()).find(_request!.pack.modelId);
    } on ModelHostException {
      if (run == _run) _fail(VoicePackError.notConfigured);
      return;
    } on Exception {
      if (run == _run) _fail(VoicePackError.connection);
      return;
    }
    if (run != _run) return;
    if (package == null) return _fail(VoicePackError.connection);
    final current = installedPackage(_request!.pack);
    if (current != null && !package.isNewerThan(current)) {
      return _drop();
    }

    final missing = await _missingSpace(package.size + package.unpackedSize);
    if (run != _run) return;
    if (missing != null) return _failSpace(missing);

    final taskId =
        '${package.id}-${package.version}-'
        '${DateTime.now().microsecondsSinceEpoch}';
    // Lưu trước khi giao việc, để app bị tắt giữa chừng vẫn tìm lại được.
    _save(_request!.copyWith(package: package, taskId: taskId));
    _phase = _Phase.waiting;
    try {
      final applied = await _applyLatestChoice(run);
      if (run != _run) return;
      if (!applied) return _fail(VoicePackError.connection);
      final started = await _inTaskOrder(
        () async =>
            run == _run &&
            await _transfer.start(
              taskId,
              package!,
              allowMobile: _request!.allowMobile,
            ),
      );
      // Lần tải thay thế đã xếp lệnh huỷ tác vụ này vào hàng đợi.
      if (run != _run) return;
      if (!started) return _fail(VoicePackError.connection);
    } on Exception {
      if (run == _run) _fail(VoicePackError.connection);
      return;
    }
    _emit();
  }

  /// Tải tiếp phần dở, hoặc tải lại khi không nối được.
  Future<void> _continue() async {
    final taskId = _request!.taskId;
    if (taskId == null) return _begin();
    final run = ++_run;
    _phase = _Phase.waiting;
    _emit();
    final applied = await _applyLatestChoice(run);
    if (run != _run) return;
    if (!applied) return _fail(VoicePackError.connection);
    final resumed = await _inTaskOrder(
      () async => run == _run && await _transfer.resume(taskId),
    );
    if (run == _run && !resumed) await _begin();
  }

  void _onTransfer(TransferUpdate update) {
    final request = _request;
    if (request == null || update.taskId != request.taskId) return;
    // Sự kiện đến muộn không được kéo lùi việc cài.
    if (_phase == _Phase.installing) return;
    // Chỉ lỗi kết nối mới còn tác vụ để chạy tiếp; các lỗi khác chờ giáo viên bấm
    // thử lại.
    if (_phase == _Phase.failed && _error != VoicePackError.connection) return;
    switch (update) {
      case TransferProgress(:final progress, :final timeRemaining):
        _phase = _Phase.running;
        _timeRemaining = timeRemaining;
        final saved = (request.progress * 20).floor();
        _request = request.copyWith(progress: progress);
        if ((progress * 20).floor() != saved) _store.writeRequest(_request!);
      case TransferStateChange(:final state):
        switch (state) {
          // Do _applyAllowMobile dừng; giữ lỗi để còn tự tải tiếp hoặc thử lại.
          case TransferState.paused when _phase == _Phase.failed:
            return;
          case TransferState.waiting || TransferState.paused:
            _phase = _Phase.waiting;
          case TransferState.running:
            _phase = _Phase.running;
          case TransferState.retrying:
            _phase = _Phase.retrying;
          case TransferState.done:
            unawaited(_install());
            return;
          case TransferState.failed:
            return _fail(VoicePackError.connection);
          case TransferState.failedStorage:
            unawaited(_failFullStorage(request.package!.size));
            return;
          case TransferState.canceled:
            // Giáo viên bấm Huỷ trên thông báo hệ thống.
            unawaited(_drop());
            return;
        }
    }
    _emit();
  }

  void _onNetwork(NetworkType type) {
    final wasBlocked = _wait != null;
    final wasOffline = _networkType == NetworkType.offline;
    _networkType = type;
    final request = _request;
    // Có 4G mà chưa được phép dùng vẫn tạo tác vụ: hệ điều hành giữ nó đến khi có
    // Wi-Fi, kể cả lúc app đã đóng.
    if (request != null &&
        _phase == _Phase.preparing &&
        wasOffline &&
        type != NetworkType.offline) {
      unawaited(_begin());
      return;
    }
    if (request != null &&
        !request.paused &&
        _phase == _Phase.failed &&
        _error == VoicePackError.connection &&
        wasBlocked &&
        _wait == null) {
      unawaited(_continue());
      return;
    }
    _emit();
  }

  Future<void> _install() {
    final run = ++_run;
    _phase = _Phase.installing;
    _emit();
    return _exclusive(() async {
      // Gói bị xoá trong lúc chờ tới lượt.
      if (run == _run) await _installArchive(_request!.package!);
    });
  }

  Future<void> _installArchive(ModelPackage package) async {
    try {
      await _store.install(package, beforeDelete: _onRetired);
      await _readInstalled();
    } on ModelCorruptedException {
      // Mở lại app không tự tải lại hàng chục MB; giáo viên bấm thử lại.
      _fail(VoicePackError.corrupted);
      return _store.clearRequest();
    } on FileSystemException {
      return _failFullStorage(package.unpackedSize);
    }
    _request = null;
    _phase = _Phase.preparing;
    _store.clearRequest();
    _emit();
  }

  /// Số MB còn thiếu để có [required] byte trống, `null` khi đủ hoặc không đo
  /// được.
  Future<int?> _missingSpace(int required) async {
    final free = await _store.freeBytes();
    if (free == null || free >= required) return null;
    return ((required - free) / bytesPerMb).ceil();
  }

  Future<void> _failFullStorage(int required) async {
    final run = ++_run;
    final missing = await _missingSpace(required);
    if (run != _run) return;
    missing == null ? _fail(VoicePackError.installFailed) : _failSpace(missing);
  }

  void _failSpace(int missingMb) =>
      _fail(VoicePackError.notEnoughSpace, missingMb: missingMb);

  void _fail(VoicePackError error, {int? missingMb}) {
    _phase = _Phase.failed;
    _error = error;
    _missingMb = missingMb;
    _emit();
  }

  void _save(DownloadRequest request) =>
      _store.writeRequest(_request = request);

  DownloadWait? get _wait => switch (_networkType) {
    NetworkType.offline => DownloadWait.network,
    NetworkType.mobile when !(_request?.allowMobile ?? false) =>
      DownloadWait.wifi,
    _ => null,
  };

  void _emit() {
    if (_changes.isClosed) return;
    _changes.add(_status = _current());
  }

  VoicePackStatus _current() {
    final request = _request;
    if (request == null) {
      if (_installed.isEmpty) return const VoicePackMissing();
      return VoicePackReady(
        voiceCount: _installed.fold(0, (sum, p) => sum + p.voiceIds.length),
      );
    }
    final DownloadRequest(:pack, :progress, :package) = request;
    final totalBytes = package?.size;
    if (_phase == _Phase.installing) return VoicePackInstalling(pack);
    // Lỗi kết nối lúc thiếu mạng sẽ tự tải tiếp khi có mạng, nên là tạm dừng.
    if (_phase == _Phase.failed &&
        (_error != VoicePackError.connection || _wait == null)) {
      return VoicePackFailed(pack, _error!, missingMb: _missingMb);
    }
    if (request.paused) {
      return VoicePackPaused(pack, progress, totalBytes: totalBytes);
    }
    final wait =
        _wait ?? (_phase == _Phase.retrying ? DownloadWait.network : null);
    if (progress == 0 && _phase != _Phase.running) {
      return VoicePackQueued(pack, wait: wait);
    }
    if (wait != null) {
      return VoicePackPaused(
        pack,
        progress,
        wait: wait,
        totalBytes: totalBytes,
      );
    }
    return VoicePackDownloading(
      pack,
      progress,
      totalBytes: totalBytes,
      timeRemaining: _phase == _Phase.running ? _timeRemaining : null,
    );
  }
}
