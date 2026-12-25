import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:background_downloader/background_downloader.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/device/network.dart';
import 'package:listening_studio/core/models/model_download_service.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/core/models/model_transfer.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:path_provider/path_provider.dart';

import 'common/app.dart';

/// Máy chủ thử trong tiến trình app: có manifest, gói model và `Range`, ngắt
/// kết nối ở lần tải đầu khi đã gửi 60%.
class _ModelServer {
  _ModelServer._(this._server, this.bytes, this.sha) {
    _server.listen(_handle);
  }

  static Future<_ModelServer> start(Uint8List bytes, {String? sha}) async =>
      _ModelServer._(
        await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
        bytes,
        sha ?? '${sha256.convert(bytes)}',
      );

  final HttpServer _server;
  final Uint8List bytes;
  final String sha;

  /// Vị trí bắt đầu của từng lần tải gói.
  final offsets = <int>[];

  Uri get manifest =>
      Uri.parse('http://127.0.0.1:${_server.port}/manifest.json');

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    if (request.uri.path == '/manifest.json') {
      response.write(
        jsonEncode({
          'models': [
            {
              'id': VoicePack.standard.modelId,
              'version': '1',
              'url': 'model.zip',
              'sha256': sha,
              'size': bytes.length,
              'voices': [
                for (var i = 0; i < 28; i++) {'id': 'voice_$i'},
              ],
            },
          ],
        }),
      );
      return response.close();
    }

    final range = RegExp(r'bytes=(\d+)-')
        .firstMatch(request.headers.value('range') ?? '');
    final start = int.parse(range?[1] ?? '0');
    offsets.add(start);
    if (range != null) {
      response
        ..statusCode = HttpStatus.partialContent
        ..headers.set(
          'Content-Range',
          'bytes $start-${bytes.length - 1}/${bytes.length}',
        );
    }
    response
      ..contentLength = bytes.length - start
      ..headers.set('Accept-Ranges', 'bytes')
      ..headers.set('ETag', '"$sha"');
    final stop = offsets.length == 1 ? bytes.length * 6 ~/ 10 : bytes.length;
    final socket = await response.detachSocket();
    try {
      for (var at = start; at < stop; at += 65536) {
        socket.add(Uint8List.sublistView(bytes, at, min(at + 65536, stop)));
        await socket.flush();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      if (stop == bytes.length) await socket.close();
    } on SocketException {
      // App đã đóng kết nối.
    }
    socket.destroy();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Dữ liệu ngẫu nhiên không nén được, nên gói tải về cũng khoảng 6 MB.
  final random = Random(7);
  final model = Uint8List.fromList(
    List.generate(6000000, (_) => random.nextInt(256)),
  );
  final archive = ZipEncoder().encodeBytes(
    Archive()..addFile(ArchiveFile.bytes('model.onnx', model)),
  );

  late Directory root;

  setUp(() async {
    final support = await getApplicationSupportDirectory();
    root = Directory('${support.path}/models_test');
    if (root.existsSync()) root.deleteSync(recursive: true);
  });
  tearDown(() async {
    if (root.existsSync()) root.deleteSync(recursive: true);
    await FileDownloader().requireWiFi(RequireWiFi.asSetByTask);
  });

  Future<(ModelStore, ModelDownloadService)> openService(
    _ModelServer server,
  ) async {
    final store = ModelStore(root, const NativeDeviceStorage());
    final service = ModelDownloadService(
      store: store,
      transfer: BackgroundModelTransfer(store, (
        notification: 'Listening Studio đang tải giọng đọc',
        cancel: 'Huỷ',
        pause: 'Tạm dừng tải',
        resume: 'Tải tiếp',
      )),
      network: DeviceNetworkMonitor(),
      loadManifest: () => fetchModelManifest(server.manifest),
    );
    addTearDown(service.close);
    addTearDown(server.close);
    await service.open();
    return (store, service);
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) fail('Không thấy $finder');
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('đứt kết nối giữa chừng: tải tiếp từ chỗ dừng rồi cài xong', (
    tester,
  ) async {
    final server = await _ModelServer.start(archive);
    final (store, service) = await openService(server);
    expect(await store.freeBytes(), greaterThan(archive.length));
    await openApp(tester, downloads: service);
    expect(find.text('Chưa có giọng đọc'), findsOneWidget);

    await service.request(VoicePack.standard, allowMobile: false);
    await waitFor(tester, find.textContaining('Đang tải giọng đọc'));
    await waitFor(tester, find.text('Đã sẵn sàng 28 giọng đọc'));
    expect(find.text('Chưa có giọng đọc'), findsNothing);

    // Lần hai xin tiếp đúng phần thiếu, không tải lại từ đầu.
    expect(server.offsets, hasLength(2));
    expect(server.offsets.first, 0);
    expect(server.offsets.last, greaterThan(archive.length ~/ 2));

    final package = (await store.installed()).single;
    final installed = File('${store.directory(package).path}/model.onnx');
    expect(sha256.convert(installed.readAsBytesSync()), sha256.convert(model));
    expect(store.archive(package).existsSync(), isFalse);
  });

  testWidgets('sai SHA256: xoá tệp và báo tải lại', (tester) async {
    final server = await _ModelServer.start(archive, sha: '0' * 64);
    final (store, service) = await openService(server);
    await openApp(tester, downloads: service);

    await service.request(VoicePack.standard, allowMobile: false);
    await waitFor(tester, find.text('File tải về bị hỏng, thử lại'));
    expect(await store.installed(), isEmpty);
    expect(
      root.listSync(recursive: true).whereType<File>(),
      isEmpty,
      reason: 'không còn tệp nào của lần tải hỏng',
    );
    // Một lần đứt rồi tải tiếp, không tải lại gói lần nữa.
    expect(server.offsets, hasLength(2));
  });

  testWidgets('hệ thống đã bỏ tác vụ đang tải: mở lại app thì tải lại', (
    tester,
  ) async {
    final server = await _ModelServer.start(archive);
    final package = (await fetchModelManifest(server.manifest))
        .find(VoicePack.standard.modelId)!;
    const taskId = 'lost-task';
    final task = DownloadTask(taskId: taskId, url: '${package.url}');
    await FileDownloader().database.updateRecord(
      TaskRecord(task, TaskStatus.running, 0.4, package.size),
    );
    final store = ModelStore(root, const NativeDeviceStorage());
    await store.prepare();
    store.writeRequest(
      DownloadRequest(
        VoicePack.standard,
        allowMobile: false,
        progress: 0.4,
        package: package,
        taskId: taskId,
      ),
    );

    final (_, service) = await openService(server);
    await openApp(tester, downloads: service);
    await waitFor(tester, find.text('Đã sẵn sàng 28 giọng đọc'));
    expect(server.offsets.first, 0);
    expect(server.offsets, hasLength(2));
    expect(await FileDownloader().database.recordForId(taskId), isNull);
  });
}
