import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_download_service.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/models/model_transfer.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import '../../support/fakes.dart';
import '../../support/model_fixtures.dart';

class _Storage implements DeviceStorage {
  int? free;

  @override
  Future<void> excludeFromBackup(String path) async {}

  @override
  Future<int?> freeBytes(String path) async => free;
}

/// Trình tải giả: test phát diễn biến và đặt tệp đã tải.
class _Transfer implements ModelTransfer {
  final _updates = StreamController<TransferUpdate>.broadcast(sync: true);
  final started = <String>[];
  final startedOnMobile = <bool>[];
  final resumed = <String>[];
  final paused = <String>[];
  final canceled = <String>[];
  bool canResume = true;
  bool canSetMobile = true;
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
    return true;
  }

  @override
  Future<bool> pause(String taskId) async {
    paused.add(taskId);
    return true;
  }

  @override
  Future<bool> resume(String taskId) async {
    resumed.add(taskId);
    return canResume;
  }

  @override
  Future<void> cancel(String taskId) async {
    canceled.add(taskId);
    // Bản thật báo đã huỷ trước khi lời gọi này trả về.
    _updates.add(TransferStateChange(taskId, TransferState.canceled));
  }

  @override
  Future<TransferState?> find(String taskId) async => saved;

  @override
  Future<bool> setAllowMobile(bool allow) async {
    allowMobile = allow;
    return canSetMobile;
  }
}

final _bytes = packModel({'model.onnx': List.filled(3000000, 7)});

void main() {
  late Directory root;
  late _Storage storage;
  late _Transfer transfer;
  late FakeNetworkMonitor network;
  late Future<ModelManifest> Function() loadManifest;
  late ModelDownloadService service;
  late ModelStore store;

  ModelManifest manifest({String? sha}) => ModelManifest([
    ModelPackage.fromJson(
      manifestEntry(_bytes, sha: sha, unpackedSize: 3000000),
    ),
    ModelPackage.fromJson(manifestEntry(_bytes, pack: VoicePack.light)),
  ]);

  Future<void> open() async {
    store = ModelStore(root, storage);
    service = ModelDownloadService(
      store: store,
      transfer: transfer,
      network: network,
      loadManifest: () => loadManifest(),
    );
    await service.open();
    addTearDown(service.close);
  }

  /// Mở lại app: trạng thái trong bộ nhớ mất, tệp trên máy còn.
  Future<void> restart() async {
    await service.close();
    await open();
    await pumpEventQueue();
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('ls_service_');
    addTearDown(() => root.deleteSync(recursive: true));
    storage = _Storage();
    transfer = _Transfer();
    network = FakeNetworkMonitor(NetworkType.wifi);
    loadManifest = () async => manifest();
    await open();
  });

  Future<void> request({bool allowMobile = false}) =>
      service.request(VoicePack.standard, allowMobile: allowMobile);

  /// Đặt tệp đã tải đúng chỗ rồi báo xong.
  Future<void> finish() async {
    final file = store.archive(manifest().models.first);
    await file.create(recursive: true);
    await file.writeAsBytes(_bytes);
    transfer.state(TransferState.done);
    await service.changes.firstWhere((s) => s is! VoicePackInstalling);
  }

  Matcher paused(DownloadWait? wait, [double progress = 0.4]) =>
      isA<VoicePackPaused>()
          .having((s) => s.wait, 'wait', wait)
          .having((s) => s.progress, 'progress', progress);
  Matcher failed(VoicePackError error) =>
      isA<VoicePackFailed>().having((s) => s.error, 'error', error);

  test('tải xong: mọi nơi nghe đều nhận tiến trình rồi báo có giọng', () async {
    final first = <VoicePackStatus>[];
    final second = <VoicePackStatus>[];
    service.changes.listen(first.add);
    service.changes.listen(second.add);

    await request();
    transfer
      ..state(TransferState.running)
      ..progress(0.12);
    await finish();
    await pumpEventQueue();

    expect(first, second);
    expect(
      first.whereType<VoicePackDownloading>().last,
      isA<VoicePackDownloading>()
          .having((s) => s.progress, 'progress', 0.12)
          .having((s) => s.totalBytes, 'totalBytes', _bytes.length),
    );
    expect(first[first.length - 2], isA<VoicePackInstalling>());
    expect(
      service.status,
      isA<VoicePackReady>().having((s) => s.voiceCount, 'voiceCount', 28),
    );
    expect(service.installed, {VoicePack.standard});

    await restart();
    expect(service.status, isA<VoicePackReady>());
    expect(transfer.started, hasLength(1));
  });

  group('mạng', () {
    test(
      'mất mạng giữa chừng rồi có lại: tải tiếp, không tạo tác vụ mới',
      () async {
        await request();
        transfer.progress(0.4);
        network.change(NetworkType.offline);
        transfer.state(TransferState.retrying);
        await pumpEventQueue();
        expect(service.status, paused(DownloadWait.network));

        network.change(NetworkType.wifi);
        transfer
          ..state(TransferState.running)
          ..progress(0.41);
        await pumpEventQueue();
        expect(
          service.status,
          isA<VoicePackDownloading>().having((s) => s.progress, 'p', 0.41),
        );
        expect(transfer.started, hasLength(1));
        expect(transfer.canceled, isEmpty);
      },
    );

    test('hết lượt thử lại lúc mất mạng: có mạng thì tự nối tiếp', () async {
      await request();
      transfer.progress(0.4);
      network.change(NetworkType.offline);
      await pumpEventQueue();
      transfer.state(TransferState.failed);
      expect(service.status, paused(DownloadWait.network));

      network.change(NetworkType.wifi);
      await pumpEventQueue();
      expect(transfer.resumed, transfer.started);
      expect(transfer.started, hasLength(1));
    });

    test('lỗi khi vẫn có mạng: báo lỗi, bấm thử lại thì nối tiếp', () async {
      await request();
      transfer
        ..progress(0.4)
        ..state(TransferState.failed);
      expect(service.status, failed(VoicePackError.connection));
      await service.retry();
      expect(transfer.resumed, transfer.started);

      // Phần dở không còn thì tải lại từ đầu.
      transfer
        ..canResume = false
        ..state(TransferState.failed);
      await service.retry();
      expect(transfer.started, hasLength(2));
    });

    test('không đọc được manifest: báo lỗi rồi thử lại được', () async {
      loadManifest = () async => throw const SocketException('x');
      await request();
      expect(service.status, failed(VoicePackError.connection));
      loadManifest = () async => manifest();
      await service.retry();
      expect(transfer.started, hasLength(1));
    });

    test(
      'bấm tải lúc offline: có dữ liệu di động vẫn chỉ tải qua Wi-Fi',
      () async {
        network.change(NetworkType.offline);
        await pumpEventQueue();
        await request();
        expect(
          service.status,
          isA<VoicePackQueued>().having(
            (s) => s.wait,
            'wait',
            DownloadWait.network,
          ),
        );
        expect(transfer.started, isEmpty);

        network.change(NetworkType.mobile);
        await pumpEventQueue();
        expect(
          service.status,
          isA<VoicePackQueued>().having(
            (s) => s.wait,
            'wait',
            DownloadWait.wifi,
          ),
        );
        // Tác vụ đã giao cho hệ điều hành nhưng chỉ được chạy khi có Wi-Fi.
        expect(transfer.startedOnMobile, [false]);

        network.change(NetworkType.wifi);
        await pumpEventQueue();
        expect(transfer.startedOnMobile, [false]);
        expect(transfer.allowMobile, isFalse);
      },
    );

    test('bấm tải lúc offline, có 4G rồi mới đồng ý dùng: tải ngay', () async {
      network.change(NetworkType.offline);
      await pumpEventQueue();
      await request();
      network.change(NetworkType.mobile);
      await pumpEventQueue();

      await request(allowMobile: true);
      await pumpEventQueue();
      expect(transfer.started, hasLength(1));
      expect(transfer.allowMobile, isTrue);

      expect(transfer.canceled, isEmpty);

      // Có Wi-Fi sau đó thì vẫn là tác vụ ấy.
      network.change(NetworkType.wifi);
      await pumpEventQueue();
      expect(transfer.started, hasLength(1));
      transfer.progress(0.1);
      expect(service.status, isA<VoicePackDownloading>());
    });

    test('đồng ý 4G khi manifest còn đang tải: chỉ một tác vụ', () async {
      final slow = Completer<ModelManifest>();
      loadManifest = () => slow.future;
      network.change(NetworkType.mobile);
      await pumpEventQueue();
      final first = request();
      await pumpEventQueue();
      final second = request(allowMobile: true);
      slow.complete(manifest());
      await (first, second).wait;
      expect(transfer.started, hasLength(1));
      expect(transfer.startedOnMobile, [true]);
    });

    test('không đặt được điều kiện Wi-Fi thì không tải', () async {
      transfer.canSetMobile = false;
      await request();
      expect(transfer.started, isEmpty);
      expect(service.status, failed(VoicePackError.connection));
    });

    test('bản build chưa có địa chỉ manifest: báo lỗi riêng', () async {
      loadManifest = () async => throw ModelHostException(Uri());
      await request();
      expect(service.status, failed(VoicePackError.notConfigured));
    });

    test(
      'đang tải thì rớt sang 4G: dừng, đồng ý dùng 4G thì tải tiếp',
      () async {
        await request();
        transfer.progress(0.4);
        network.change(NetworkType.mobile);
        await pumpEventQueue();
        expect(service.status, paused(DownloadWait.wifi));

        await request(allowMobile: true);
        expect(transfer.allowMobile, isTrue);
        expect(service.status, isA<VoicePackDownloading>());
        expect(transfer.started, hasLength(1));
      },
    );
  });

  test('sai SHA256: xoá tệp, báo hỏng, thử lại tải từ đầu', () async {
    loadManifest = () async => manifest(sha: '0' * 64);
    await request();
    await finish();
    expect(service.status, failed(VoicePackError.corrupted));
    expect(store.archive(manifest().models.first).existsSync(), isFalse);
    expect(await store.installed(), isEmpty);

    loadManifest = () async => manifest();
    await service.retry();
    expect(transfer.started, hasLength(2));
    await finish();
    expect(service.status, isA<VoicePackReady>());
  });

  test('gói hỏng: tác vụ cũ chạy lại không đè lên thông báo lỗi', () async {
    loadManifest = () async => manifest(sha: '0' * 64);
    await request();
    await finish();
    final seen = <VoicePackStatus>[];
    service.changes.listen(seen.add);

    transfer
      ..state(TransferState.waiting)
      ..state(TransferState.running)
      ..progress(0.3)
      ..state(TransferState.done);
    await pumpEventQueue();
    expect(seen, isEmpty);
    expect(service.status, failed(VoicePackError.corrupted));
  });

  test('hết dung lượng: chưa tải gì, báo đúng số MB còn thiếu', () async {
    final required = _bytes.length + 3000000;
    storage.free = required - 1500001;
    await request();
    expect(
      service.status,
      isA<VoicePackFailed>()
          .having((s) => s.error, 'error', VoicePackError.notEnoughSpace)
          .having((s) => s.missingMb, 'missingMb', 2),
    );
    expect(transfer.started, isEmpty);

    storage.free = required;
    await service.retry();
    expect(transfer.started, hasLength(1));
  });

  test('tự tạm dừng: đứng yên qua lần mở lại, bấm tiếp mới tải', () async {
    await request();
    transfer.progress(0.4);
    await service.pause();
    transfer.state(TransferState.paused);
    network
      ..change(NetworkType.offline)
      ..change(NetworkType.wifi);
    await pumpEventQueue();
    expect(service.status, paused(null));

    transfer.saved = TransferState.paused;
    await restart();
    expect(service.status, paused(null));
    expect(transfer.resumed, isEmpty);

    await service.resume();
    expect(transfer.resumed, transfer.started);
    expect(service.status, isA<VoicePackDownloading>());
  });

  group('mở lại app khi đang tải dở', () {
    for (final (state, resumes, starts) in [
      (TransferState.running, 0, 1),
      (TransferState.paused, 1, 1),
      (TransferState.failed, 1, 1),
    ]) {
      test('tác vụ ${state.name}', () async {
        await request();
        transfer
          ..progress(0.4)
          ..saved = state;
        await restart();
        expect(
          service.status,
          isA<VoicePackDownloading>().having((s) => s.progress, 'p', 0.4),
        );
        expect(transfer.resumed, hasLength(resumes));
        expect(transfer.started, hasLength(starts));
      });
    }

    test('hệ thống đã bỏ tác vụ, không còn phần dở: tải lại từ đầu', () async {
      await request();
      transfer
        ..progress(0.4)
        ..saved = null
        ..canResume = false;
      await restart();
      expect(transfer.started, hasLength(2));
      expect(transfer.started.toSet(), hasLength(2));
    });

    test('đã tải xong lúc app đóng thì cài luôn', () async {
      await request();
      final file = store.archive(manifest().models.first);
      await file.create(recursive: true);
      await file.writeAsBytes(_bytes);
      await service.close();
      await open();
      if (service.status is! VoicePackReady) {
        await service.changes.firstWhere((s) => s is VoicePackReady);
      }
      expect(transfer.started, hasLength(1));
    });

    test('giáo viên đã huỷ trên thông báo thì không tự tải lại', () async {
      await request();
      transfer.saved = TransferState.canceled;
      await restart();
      expect(service.status, isA<VoicePackMissing>());
      expect(store.readRequest(), isNull);
    });
  });

  test('huỷ: bỏ yêu cầu đang chờ, không đụng gói đang tải', () async {
    await request();
    transfer.progress(0.4);
    await service.cancelRequest();
    expect(service.status, isA<VoicePackDownloading>());

    network.change(NetworkType.offline);
    await pumpEventQueue();
    await service.cancelRequest();
    expect(service.status, isA<VoicePackMissing>());
    expect(transfer.canceled, transfer.started);
  });

  test('chọn gói khác thì bỏ gói đang tải', () async {
    await request();
    transfer.progress(0.4);
    await service.request(VoicePack.light, allowMobile: false);
    expect(transfer.canceled, contains(transfer.started.first));
    expect(transfer.started, hasLength(2));
    // Sự kiện muộn của tác vụ cũ không ảnh hưởng gói mới.
    expect(
      service.status,
      isA<VoicePackQueued>().having((s) => s.pack, 'pack', VoicePack.light),
    );
  });
}
