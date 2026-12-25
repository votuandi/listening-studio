import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_download_service.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/models/model_transfer.dart';
import 'package:listening_studio/core/models/voice_pack_status.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import '../../support/fakes.dart';
import '../../support/model_fixtures.dart';

/// Kho mà test quyết định lúc nào dọn xong phần tải dở, từng lượt một.
class _GatedStore extends ModelStore {
  _GatedStore(super.root, super.storage);

  /// `null` là xoá trên đĩa thật; `true` là chờ [finishClearing]; `false` là
  /// xong ngay, để test không phụ thuộc tốc độ đĩa.
  bool? gated;
  final _clearing = <Completer<void>>[];

  @override
  Future<void> clearDownloads() {
    if (gated == null) return super.clearDownloads();
    if (!gated!) return Future.value();
    final clearing = Completer<void>();
    _clearing.add(clearing);
    return clearing.future;
  }

  /// Dọn xong lần lượt; lượt trước chạy hết phần tiếp theo rồi mới tới lượt sau.
  Future<void> finishClearing() async {
    gated = false;
    while (_clearing.isNotEmpty) {
      _clearing.removeAt(0).complete();
      await pumpEventQueue();
    }
  }
}

final _bytes = packModel({'model.onnx': List.filled(3000000, 7)});

void main() {
  late Directory root;
  late FakeDeviceStorage storage;
  late FakeModelTransfer transfer;
  late FakeNetworkMonitor network;
  late Future<ModelManifest> Function() loadManifest;
  late ModelDownloadService service;
  late _GatedStore store;

  ModelManifest manifest({String? sha}) => ModelManifest([
    ModelPackage.fromJson(
      manifestEntry(_bytes, sha: sha, unpackedSize: 3000000),
    ),
    ModelPackage.fromJson(manifestEntry(_bytes, pack: VoicePack.light)),
  ]);

  Future<void> open() async {
    store = _GatedStore(root, storage);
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
    storage = FakeDeviceStorage();
    transfer = FakeModelTransfer();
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

  group('mỗi gói chỉ một tác vụ tại một thời điểm', () {
    setUp(() => store.gated = true);

    void expectOneTask({required bool onMobile}) {
      expect(transfer.started, hasLength(1));
      expect(transfer.startedOnMobile, [onMobile]);
      expect(transfer.allowMobile, onMobile);
      expect(transfer.active, transfer.started.toSet());
      expect(store.readRequest()!.taskId, transfer.started.single);
    }

    for (final last in [true, false]) {
      test('bấm lần hai khi lần đầu còn dọn tệp cũ, lựa chọn 4G sau cùng là '
          '$last', () async {
        final first = request(allowMobile: !last);
        await pumpEventQueue();
        final second = request(allowMobile: last);
        await pumpEventQueue();
        expect(transfer.started, isEmpty);
        await store.finishClearing();
        await (first, second).wait;
        expectOneTask(onMobile: last);
      });
    }

    test('bấm liên tiếp năm lần', () async {
      final taps = [for (var i = 0; i < 5; i++) request(allowMobile: i.isOdd)];
      await store.finishClearing();
      await Future.wait(taps);
      expectOneTask(onMobile: false);
    });

    test('mạng đổi khi lần đầu còn dọn tệp cũ', () async {
      network.change(NetworkType.offline);
      await pumpEventQueue();
      final first = request();
      await pumpEventQueue();
      network.change(NetworkType.mobile);
      await pumpEventQueue();
      network.change(NetworkType.wifi);
      await pumpEventQueue();
      await store.finishClearing();
      await first;
      await pumpEventQueue();
      expectOneTask(onMobile: false);
    });

    test('huỷ khi lần đầu còn dọn tệp cũ: không tải gì', () async {
      final first = request();
      await pumpEventQueue();
      final cancel = service.cancelRequest();
      expect(service.status, isA<VoicePackMissing>());
      await store.finishClearing();
      await (first, cancel).wait;
      expect(transfer.started, isEmpty);
      expect(service.status, isA<VoicePackMissing>());
      expect(store.readRequest(), isNull);
    });

    test('huỷ rồi tải lại khi lần đầu còn dọn tệp cũ', () async {
      final first = request(allowMobile: true);
      await pumpEventQueue();
      final cancel = service.cancelRequest();
      final second = request();
      await store.finishClearing();
      await (first, cancel, second).wait;
      expectOneTask(onMobile: false);
    });

    test('chọn gói khác rồi quay lại khi còn dọn tệp cũ', () async {
      final first = request();
      await pumpEventQueue();
      final other = service.request(VoicePack.light, allowMobile: false);
      await pumpEventQueue();
      final back = request();
      await store.finishClearing();
      await (first, other, back).wait;
      expectOneTask(onMobile: false);
      expect(transfer.started.single, startsWith(VoicePack.standard.modelId));
    });

    test('huỷ rồi tải lại khi hệ thống còn đang nhận tác vụ', () async {
      store.gated = false;
      final launching = transfer.launching = Completer();
      final first = request();
      await pumpEventQueue();
      expect(transfer.started, hasLength(1));
      store.gated = true;
      final cancel = service.cancelRequest();
      final second = request();
      await pumpEventQueue();
      await store.finishClearing();
      // Tác vụ cũ chưa nhận xong nên chưa huỷ được: chưa giao tác vụ mới.
      expect(transfer.started, hasLength(1));
      launching.complete();
      await (first, cancel, second).wait;
      expect(transfer.started, hasLength(2));
      expect(transfer.mostActive, 1);
      expect(transfer.active, {store.readRequest()!.taskId});
    });

    test('tạm dừng khi hệ thống còn đang nhận tác vụ', () async {
      store.gated = false;
      final launching = transfer.launching = Completer();
      final first = request();
      await pumpEventQueue();
      final pause = service.pause();
      await pumpEventQueue();
      expect(transfer.paused, isEmpty);
      launching.complete();
      await (first, pause).wait;
      expect(transfer.paused, transfer.started);
      expect(service.status, isA<VoicePackPaused>());
    });

    test('huỷ khi hệ thống còn đang nối lại tác vụ', () async {
      store.gated = false;
      await request();
      transfer
        ..state(TransferState.failed)
        ..active.clear();
      final launching = transfer.launching = Completer();
      final retry = service.retry();
      await pumpEventQueue();
      expect(transfer.resumed, hasLength(1));
      final cancel = service.cancelRequest();
      await pumpEventQueue();
      launching.complete();
      await (retry, cancel).wait;
      expect(transfer.active, isEmpty);
      expect(service.status, isA<VoicePackMissing>());
    });

    test('lỗi manifest rồi bấm thử lại và tải liên tiếp', () async {
      store.gated = false;
      loadManifest = () async => throw const SocketException('x');
      await request();
      final slow = Completer<ModelManifest>();
      loadManifest = () => slow.future;
      final taps = [
        service.retry(),
        service.retry(),
        request(allowMobile: true),
        request(),
      ];
      await pumpEventQueue();
      slow.complete(manifest());
      await Future.wait(taps);
      expectOneTask(onMobile: false);
    });
  });

  group('rút lại đồng ý 4G trước khi tác vụ chạy: chờ chặn xong mới chạy', () {
    setUp(() => store.gated = false);

    /// Đồng ý 4G rồi rút lại khi lệnh đầu chưa có hiệu lực.
    Future<void> revoke(Future<void> Function() begin) async {
      final allowing = transfer.settingMobile = Completer();
      final first = begin();
      await pumpEventQueue();
      expect(transfer.allowMobile, isTrue);
      final blocking = transfer.settingMobile = Completer();
      final second = request();
      allowing.complete();
      await pumpEventQueue();
      expect(transfer.active, isEmpty);
      blocking.complete();
      await (first, second).wait;
      expect(transfer.active, hasLength(1));
      expect(transfer.allowMobile, isFalse);
    }

    test('lần tải mới', () async {
      await revoke(() => request(allowMobile: true));
      expect(transfer.startedOnMobile, [false]);
    });

    test('tải tiếp sau khi lỗi', () async {
      await request(allowMobile: true);
      transfer
        ..state(TransferState.failed)
        ..active.clear();
      await revoke(service.retry);
      expect(transfer.resumed, transfer.started);
    });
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

  group('đổi quyền dùng 4G khi đang tải mà không áp dụng được', () {
    setUp(() async {
      await request();
      transfer.progress(0.4);
      network.change(NetworkType.mobile);
      await pumpEventQueue();
      expect(service.status, paused(DownloadWait.wifi));
    });

    test('cho phép 4G: báo lỗi, thử lại thì tải tiếp', () async {
      transfer.canSetMobile = false;
      await request(allowMobile: true);
      expect(service.status, failed(VoicePackError.connection));
      expect(transfer.paused, isEmpty);

      transfer.canSetMobile = true;
      await service.retry();
      expect(transfer.resumed, transfer.started);
      expect(service.status, isA<VoicePackDownloading>());
    });

    test('hệ thống áp dụng muộn: thẻ lỗi nhường cho tiến trình', () async {
      transfer.canSetMobile = false;
      await request(allowMobile: true);
      transfer
        ..state(TransferState.running)
        ..progress(0.5);
      expect(service.status, isA<VoicePackDownloading>());
    });

    test('bỏ phép 4G: dừng hẳn, có Wi-Fi thì tự tải tiếp', () async {
      await request(allowMobile: true);
      transfer
        ..state(TransferState.running)
        ..progress(0.5)
        ..canSetMobile = false;
      await request();
      expect(transfer.paused, transfer.started);
      transfer.state(TransferState.paused);
      expect(service.status, paused(DownloadWait.wifi, 0.5));

      transfer.canSetMobile = true;
      network.change(NetworkType.wifi);
      await pumpEventQueue();
      expect(transfer.resumed, transfer.started);
    });

    test('gói bị xoá trong lúc chờ: không báo lỗi của lần tải cũ', () async {
      transfer
        ..canSetMobile = false
        ..settingMobile = Completer();
      final changing = request(allowMobile: true);
      await service.remove(VoicePack.standard);
      transfer.settingMobile!.complete();
      await changing;
      expect(service.status, isA<VoicePackMissing>());
    });
  });

  group('quản lý gói', () {
    ModelPackage package(VoicePack pack, [String version = '1']) =>
        ModelPackage.fromJson(
          manifestEntry(_bytes, pack: pack, version: version),
        );

    void serve(List<ModelPackage> packages) =>
        loadManifest = () async => ModelManifest(packages);

    /// Đặt tệp đã tải rồi báo xong; trả về ngay khi bắt đầu cài.
    Future<void> deliver(ModelPackage package) async {
      final file = store.archive(package);
      await file.create(recursive: true);
      await file.writeAsBytes(_bytes);
      transfer.state(TransferState.done);
    }

    Future<void> install(VoicePack pack, [String version = '1']) async {
      serve([package(pack, version)]);
      await service.request(pack, allowMobile: false);
      await deliver(package(pack, version));
      await service.changes.firstWhere((s) => s is! VoicePackInstalling);
      expect(service.status, isA<VoicePackReady>());
    }

    File model(VoicePack pack, [String version = '1']) =>
        File('${store.directory(package(pack, version)).path}/model.onnx');

    test('gói cài trước là mặc định; cài thêm không đổi, chọn thì đổi và còn '
        'sau khi mở lại', () async {
      await install(VoicePack.light);
      expect(service.defaultPack, VoicePack.light);
      await install(VoicePack.standard);
      expect(service.defaultPack, VoicePack.light);
      await restart();
      expect(service.defaultPack, VoicePack.light);

      await service.setDefault(VoicePack.standard);
      await restart();
      expect(service.defaultPack, VoicePack.standard);
    });

    test('không đặt được gói chưa cài làm mặc định', () async {
      await install(VoicePack.light);
      await service.setDefault(VoicePack.standard);
      expect(service.defaultPack, VoicePack.light);
    });

    test('dung lượng đo từ đĩa, gói đã xoá không còn', () async {
      await install(VoicePack.standard);
      await install(VoicePack.light);
      final sizes = await service.sizes();
      expect(sizes.keys, VoicePack.values);
      // model.onnx 3 MB cộng package.json.
      for (final size in sizes.values) {
        expect(size, inInclusiveRange(3000001, 3010000));
      }
      await service.remove(VoicePack.light);
      expect((await service.sizes()).keys, [VoicePack.standard]);
    });

    test('xoá gói mặc định: mất tệp, chuyển sang gói còn lại', () async {
      await install(VoicePack.standard);
      await install(VoicePack.light);
      await service.remove(VoicePack.standard);
      expect(service.defaultPack, VoicePack.light);
      expect(service.installed, {VoicePack.light});
      expect(service.status, isA<VoicePackReady>());
      expect(model(VoicePack.standard).parent.parent.existsSync(), isFalse);
      expect(model(VoicePack.light).existsSync(), isTrue);

      await restart();
      expect(service.defaultPack, VoicePack.light);
      // Cài lại gói cũ thì nó không tự giành lại vị trí mặc định.
      await install(VoicePack.standard);
      expect(service.defaultPack, VoicePack.light);
    });

    test('xoá gói cuối cùng rồi cài gói khác', () async {
      await install(VoicePack.standard);
      await service.remove(VoicePack.standard);
      expect(service.status, isA<VoicePackMissing>());
      expect(service.defaultPack, isNull);
      await restart();
      expect(service.status, isA<VoicePackMissing>());
      await install(VoicePack.light);
      expect(service.defaultPack, VoicePack.light);
    });

    test(
      'gói rời danh sách trước, tệp chỉ mất sau khi model được trả',
      () async {
        await install(VoicePack.standard);
        final released = Completer<void>();
        var calls = 0;
        service.releaseModel = () {
          calls++;
          expect(service.installed, isEmpty);
          return released.future;
        };
        final removing = service.remove(VoicePack.standard);
        await service.changes.firstWhere((s) => s is VoicePackMissing);
        await pumpEventQueue();
        expect(calls, 1);
        expect(model(VoicePack.standard).existsSync(), isTrue);
        released.complete();
        await removing;
        expect(model(VoicePack.standard).existsSync(), isFalse);
      },
    );

    test('app bị tắt khi đang xoá: mở lại thì dọn nốt', () async {
      await install(VoicePack.standard);
      service.releaseModel = () => Completer<void>().future;
      unawaited(service.remove(VoicePack.standard));
      await service.changes.firstWhere((s) => s is VoicePackMissing);
      expect(model(VoicePack.standard).existsSync(), isTrue);
      await restart();
      expect(service.status, isA<VoicePackMissing>());
      expect(model(VoicePack.standard).existsSync(), isFalse);
    });

    test(
      'có bản mới: bản cũ dùng được đến khi cài xong rồi mới bị xoá',
      () async {
        await install(VoicePack.standard);
        await install(VoicePack.light);
        serve([package(VoicePack.standard, '1.1')]);
        await request();
        transfer.progress(0.4);
        expect(service.installed, VoicePack.values.toSet());
        expect(service.installedPackage(VoicePack.standard)!.version, '1');
        var released = false;
        service.releaseModel = () async {
          released = true;
          expect(service.installedPackage(VoicePack.standard)!.version, '1.1');
          expect(model(VoicePack.standard).existsSync(), isTrue);
        };
        await deliver(package(VoicePack.standard, '1.1'));
        await service.changes.firstWhere((s) => s is VoicePackReady);
        expect(released, isTrue);
        expect(service.defaultPack, VoicePack.standard);
        expect(model(VoicePack.standard).existsSync(), isFalse);
        expect(model(VoicePack.standard, '1.1').existsSync(), isTrue);
      },
    );

    test('manifest cũ hơn hoặc bằng bản đang cài thì không tải', () async {
      await install(VoicePack.standard, '1.10');
      for (final version in ['1.9', '1.10']) {
        serve([package(VoicePack.standard, version)]);
        await request();
        expect(service.status, isA<VoicePackReady>(), reason: version);
      }
      expect(transfer.started, hasLength(1));
    });

    test('xoá khi đang tải bản mới của chính nó: bỏ cả lần tải', () async {
      await install(VoicePack.standard);
      serve([package(VoicePack.standard, '2')]);
      await request();
      transfer.progress(0.4);
      await service.remove(VoicePack.standard);
      expect(service.status, isA<VoicePackMissing>());
      expect(transfer.canceled, contains(transfer.started.last));
      expect(store.readRequest(), isNull);
      expect(model(VoicePack.standard).existsSync(), isFalse);
    });

    test('xoá khi đang tải gói khác: lần tải vẫn chạy', () async {
      await install(VoicePack.standard);
      serve([package(VoicePack.light)]);
      await service.request(VoicePack.light, allowMobile: false);
      transfer.progress(0.4);
      await service.remove(VoicePack.standard);
      expect(service.status, isA<VoicePackDownloading>());
      expect(service.defaultPack, isNull);
      await deliver(package(VoicePack.light));
      await service.changes.firstWhere((s) => s is VoicePackReady);
      expect(service.defaultPack, VoicePack.light);
    });

    test('xoá đúng lúc đang cài bản mới: cài xong rồi xoá hết', () async {
      await install(VoicePack.standard);
      serve([package(VoicePack.standard, '2')]);
      await request();
      await deliver(package(VoicePack.standard, '2'));
      expect(service.status, isA<VoicePackInstalling>());
      await service.remove(VoicePack.standard);
      expect(service.status, isA<VoicePackMissing>());
      expect(await store.installed(), isEmpty);
      expect(model(VoicePack.standard, '2').existsSync(), isFalse);
    });
  });
}
