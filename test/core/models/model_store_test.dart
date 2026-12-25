import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import '../../support/model_fixtures.dart';

class _Storage implements DeviceStorage {
  final excluded = <String>[];

  @override
  Future<void> excludeFromBackup(String path) async => excluded.add(path);

  @override
  Future<int?> freeBytes(String path) async => null;
}

void main() {
  late Directory root;
  late _Storage storage;
  late ModelStore store;

  setUp(() async {
    final parent = Directory.systemTemp.createTempSync('ls_models_');
    addTearDown(() => parent.deleteSync(recursive: true));
    root = Directory('${parent.path}/models');
    store = ModelStore(root, storage = _Storage());
    await store.prepare();
  });

  Future<void> download(String name, List<int> bytes) async {
    final file = File('${root.path}/downloads/$name');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  test('thư mục model được đặt cờ không sao lưu', () {
    expect(storage.excluded, [root.path]);
  });

  test('cài gói: giải nén đủ tệp, xoá tệp tải, lần sau vẫn thấy', () async {
    final bytes = packModel({
      'model.onnx': List.filled(5000, 7),
      'data/tokens.txt': [1, 2],
    });
    final package = modelPackage(bytes);
    await download(ModelStore.archiveName(package), bytes);
    await store.install(package);

    final directory = store.directory(package).path;
    expect(File('$directory/model.onnx').lengthSync(), 5000);
    expect(File('$directory/data/tokens.txt').readAsBytesSync(), [1, 2]);
    expect(store.archive(package).existsSync(), isFalse);

    final installed = await ModelStore(root, storage).installed();
    expect(installed.single.id, VoicePack.standard.modelId);
    expect(installed.single.voiceIds, hasLength(28));
  });

  test('cài bản mới thì bản cũ bị xoá', () async {
    for (final version in ['1', '2']) {
      final bytes = packModel({'model.onnx': version.codeUnits});
      final package = modelPackage(bytes, version: version);
      await download(ModelStore.archiveName(package), bytes);
      await store.install(package);
    }
    expect((await store.installed()).single.version, '2');
    expect(
      Directory('${root.path}/installed/${VoicePack.standard.modelId}')
          .listSync(),
      hasLength(1),
    );
  });

  final good = packModel({'model.onnx': List.filled(5000, 7)});
  for (final (name, bytes, sha) in [
    ('sai SHA256', good, '0' * 64),
    ('không phải zip', List.filled(100, 1), null),
    (
      'tệp thoát khỏi thư mục',
      packModel({
        '../../evil': [1],
      }),
      null,
    ),
  ]) {
    test('$name: báo hỏng, xoá tệp, không để lại gói dở', () async {
      final package = modelPackage(bytes, sha: sha);
      await download(ModelStore.archiveName(package), bytes);
      await expectLater(
        store.install(package),
        throwsA(isA<ModelCorruptedException>()),
      );
      expect(store.archive(package).existsSync(), isFalse);
      expect(await store.installed(), isEmpty);
      expect(File('${root.path}/evil').existsSync(), isFalse);
      expect(File('${root.path}/installed/evil').existsSync(), isFalse);
    });
  }

  test('yêu cầu tải ghi xuống đọc lại như cũ, tệp hỏng coi như không có', () {
    final package = modelPackage(good);
    store.writeRequest(
      DownloadRequest(
        VoicePack.light,
        allowMobile: true,
        paused: true,
        progress: 0.4,
        package: package,
        taskId: 'x',
      ),
    );
    final request = store.readRequest()!;
    expect(request.pack, VoicePack.light);
    expect(request.allowMobile, isTrue);
    expect(request.paused, isTrue);
    expect(request.progress, 0.4);
    expect(request.taskId, 'x');
    expect(request.package!.sha256, package.sha256);

    File('${root.path}/request.json').writeAsStringSync('{');
    expect(store.readRequest(), isNull);
  });

  test('mở app dọn bản cài và bản gỡ dở, giữ gói dùng được', () async {
    final bytes = packModel({'model.onnx': List.filled(5000, 7)});
    final package = modelPackage(bytes);
    await download(ModelStore.archiveName(package), bytes);
    await store.install(package);
    final base = '${root.path}/installed';
    for (final path in [
      '$base/${package.id}/2.partial/package.json',
      '$base/${package.id}/0/model.onnx',
      '$base/kitten-nano-int8/1/model.onnx',
    ]) {
      await File(path).create(recursive: true);
    }
    await store.clearLeftovers();
    expect(
      Directory(base)
          .listSync(recursive: true)
          .whereType<File>()
          .map((file) => file.path),
      unorderedEquals([
        '${store.directory(package).path}/model.onnx',
        '${store.directory(package).path}/package.json',
      ]),
    );
    expect(await store.size(package), greaterThan(5000));
  });
}
