import 'dart:async';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:path/path.dart' as p;

import 'model_manifest.dart';
import 'model_store.dart';

/// Diễn biến của một tác vụ tải.
sealed class TransferUpdate {
  const TransferUpdate(this.taskId);

  final String taskId;
}

class TransferProgress extends TransferUpdate {
  const TransferProgress(super.taskId, this.progress, {this.timeRemaining});

  /// Từ 0 đến 1.
  final double progress;
  final Duration? timeRemaining;
}

enum TransferState {
  /// Đang xếp hàng, thường là chờ mạng đúng loại.
  waiting,
  running,

  /// Vừa lỗi mạng, hệ thống sẽ tự thử lại từ chỗ dừng.
  retrying,
  paused,
  done,
  failed,
  failedStorage,
  canceled,
}

class TransferStateChange extends TransferUpdate {
  const TransferStateChange(super.taskId, this.state);

  final TransferState state;
}

/// Phần tải tệp của [ModelStore]: chạy nền và tải tiếp được.
abstract interface class ModelTransfer {
  Stream<TransferUpdate> get updates;

  /// Nối lại với các tác vụ của lần chạy trước và phát những gì đã bỏ lỡ.
  Future<void> open();

  Future<bool> start(
    String taskId,
    ModelPackage package, {
    required bool allowMobile,
  });
  Future<bool> pause(String taskId);

  /// Tải tiếp từ chỗ dừng. `false` khi không còn phần tải dở để nối.
  Future<bool> resume(String taskId);
  Future<void> cancel(String taskId);

  /// Trạng thái gần nhất, `null` khi hệ thống không còn giữ tác vụ.
  Future<TransferState?> find(String taskId);

  /// `false` thì hệ điều hành chỉ tải qua Wi-Fi, kể cả khi app chạy nền.
  /// Trả về khi thay đổi đã có hiệu lực, `false` khi không áp dụng được.
  Future<bool> setAllowMobile(bool allow);
}

/// Chữ hiện ngoài app, đọc từ l10n ở nơi khởi tạo.
typedef TransferLabels = ({
  String notification,
  String cancel,
  String pause,
  String resume,
});

class BackgroundModelTransfer implements ModelTransfer {
  BackgroundModelTransfer(this._store, this._labels);

  static const _group = 'voice_models';

  final ModelStore _store;
  final TransferLabels _labels;
  final _downloader = FileDownloader();
  final _updates = StreamController<TransferUpdate>.broadcast();
  Future<void>? _opened;

  late final _wifi = WifiRequirement(
    read: _downloader.getRequireWiFiSetting,
    write: _downloader.requireWiFi,
  );

  @override
  Stream<TransferUpdate> get updates => _updates.stream;

  @override
  Future<void> open() => _opened ??= _open();

  Future<void> _open() async {
    await _downloader.configure(
      // Tệp dở nằm trong thư mục model để được loại khỏi sao lưu và dọn được.
      androidConfig: [(Config.tempFilePath, _store.partial.path)],
      iOSConfig: [
        // Mặc định 4 giờ, ngắn hơn một đêm chờ Wi-Fi.
        (Config.resourceTimeout, const Duration(days: 7)),
        (
          Config.localize,
          {
            'Cancel': _labels.cancel,
            'Pause': _labels.pause,
            'Resume': _labels.resume,
          },
        ),
      ],
    );
    _downloader
      ..configureNotificationForGroup(
        _group,
        running: TaskNotification(_labels.notification, '{progress}'),
        progressBar: true,
      )
      ..registerCallbacks(
        group: _group,
        taskStatusCallback: _onStatus,
        taskProgressCallback: _onProgress,
      );
    // Plugin so DB với hàng đợi của hệ thống sau 5 giây; tác vụ tải xong đúng lúc
    // đó bị tưởng là đã mất và tải lại từ đầu. [find] tự nhận ra tác vụ đã mất.
    await _downloader.start(doRescheduleKilledTasks: false);
  }

  void _onStatus(TaskStatusUpdate update) => _updates.add(
    TransferStateChange(
      update.task.taskId,
      _state(update.status, update.exception),
    ),
  );

  void _onProgress(TaskProgressUpdate update) {
    // Số âm là mã trạng thái, đã có ở _onStatus.
    if (update.progress < 0) return;
    _updates.add(
      TransferProgress(
        update.task.taskId,
        update.progress,
        timeRemaining: update.hasTimeRemaining ? update.timeRemaining : null,
      ),
    );
  }

  static TransferState _state(TaskStatus status, TaskException? exception) =>
      switch (status) {
        TaskStatus.enqueued => TransferState.waiting,
        TaskStatus.running => TransferState.running,
        TaskStatus.waitingToRetry => TransferState.retrying,
        TaskStatus.paused => TransferState.paused,
        TaskStatus.complete => TransferState.done,
        TaskStatus.canceled => TransferState.canceled,
        TaskStatus.failed when exception is TaskFileSystemException =>
          TransferState.failedStorage,
        TaskStatus.failed || TaskStatus.notFound => TransferState.failed,
      };

  @override
  Future<bool> start(
    String taskId,
    ModelPackage package, {
    required bool allowMobile,
  }) async {
    await open();
    return _downloader.enqueue(
      DownloadTask(
        taskId: taskId,
        url: '${package.url}',
        filename: ModelStore.archiveName(package),
        baseDirectory: BaseDirectory.applicationSupport,
        directory: p.join(
          p.basename(_store.root.path),
          ModelStore.downloadsName,
        ),
        group: _group,
        updates: Updates.statusAndProgress,
        requiresWiFi: !allowMobile,
        allowPause: true,
        retries: 5,
        options: TaskOptions(
          retryConfig: const RetryConfig(
            maxTotalRetries: 100,
            // Có mạng lại thì không bắt chờ lâu mới tải tiếp.
            maxRetryDelay: Duration(seconds: 30),
          ),
        ),
      ),
    );
  }

  @override
  Future<bool> pause(String taskId) async {
    final task = await _task(taskId);
    return task is DownloadTask && await _downloader.pause(task);
  }

  @override
  Future<bool> resume(String taskId) async {
    final task = await _task(taskId);
    return task is DownloadTask && await _downloader.resume(task);
  }

  @override
  Future<void> cancel(String taskId) async {
    await open();
    await _downloader.cancelTaskWithId(taskId);
    await _downloader.database.deleteRecordWithId(taskId);
  }

  @override
  Future<TransferState?> find(String taskId) async {
    await open();
    // Hỏi hệ thống trước DB: tải xong giữa hai lần đọc thì DB đã ghi là xong.
    final alive = await _downloader.taskForId(taskId) != null;
    final record = await _downloader.database.recordForId(taskId);
    if (record == null) return null;
    final active = switch (record.status) {
      TaskStatus.enqueued ||
      TaskStatus.running ||
      TaskStatus.waitingToRetry => true,
      _ => false,
    };
    if (active && !alive) return null;
    return _state(record.status, record.exception);
  }

  Future<Task?> _task(String taskId) async {
    await open();
    return (await _downloader.database.recordForId(taskId))?.task;
  }

  @override
  Future<bool> setAllowMobile(bool allow) async {
    if (!Platform.isAndroid && !Platform.isIOS) return true;
    return _wifi.set(allow ? RequireWiFi.forNoTasks : RequireWiFi.forAllTasks);
  }
}

/// Cài đặt "chỉ tải qua Wi-Fi" chung cho mọi tác vụ. Nó được ưu tiên hơn
/// `requiresWiFi` của tác vụ và còn lại từ lần tải trước, nên phải đổi cả nó.
class WifiRequirement {
  WifiRequirement({
    required this._read,
    required this._write,
    this._timeout = const Duration(seconds: 20),
  });

  final Future<RequireWiFi> Function() _read;
  final Future<void> Function(RequireWiFi) _write;
  final Duration _timeout;

  /// Yêu cầu gửi gần nhất.
  RequireWiFi? _sent;

  /// Lệnh gần nhất quá hạn: có thể đã mất, cũng có thể còn trong hàng đợi và áp
  /// dụng sau. Giá trị đọc được lúc này không đáng tin.
  bool _unsure = false;

  /// Trả về khi thay đổi đã có hiệu lực, `false` khi quá hạn.
  Future<bool> set(RequireWiFi requirement) async {
    final previous = _unsure ? null : _sent ?? await _read();
    _unsure = false;
    _sent = requirement;
    if (previous != requirement) {
      // Android tạm dừng rồi tải tiếp với điều kiện mới; iOS phải tải lại từ đầu.
      await _write(requirement);
    }
    // Android áp dụng qua hàng đợi, có khi sau vài giây. So với yêu cầu mới nhất
    // vì giáo viên có thể đổi ý trong lúc chờ.
    final clock = Stopwatch()..start();
    while (await _read() != _sent) {
      if (clock.elapsed > _timeout) {
        if (_sent == requirement) _unsure = true;
        return false;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return true;
  }
}
