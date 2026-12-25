import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/device/device_storage.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/core/models/model_store.dart';
import 'package:listening_studio/domain/voice_pack.dart';
import 'package:path_provider/path_provider.dart';

/// Gói do `tool/pack_models.dart` tạo, đẩy vào máy bằng `adb push` theo
/// `docs/model-manifest.md`. Model quá nặng để commit nên thiếu gói thì các
/// test đọc bằng model thật bị bỏ qua (skip), không tính là đạt.
final _packs = Directory('/data/local/tmp/ls_model_packs');
final _manifest = File('${_packs.path}/manifest.json');

bool get hasModelPacks => _manifest.existsSync();

/// Thư mục model trống, xoá khi test xong.
Future<ModelStore> openStore() async {
  final support = await getApplicationSupportDirectory();
  final root = Directory('${support.path}/models_tts_test');
  if (root.existsSync()) root.deleteSync(recursive: true);
  addTearDown(() => root.deleteSync(recursive: true));
  final store = ModelStore(root, const NativeDeviceStorage());
  await store.prepare();
  return store;
}

Future<void> installPack(ModelStore store, VoicePack pack) async {
  final packages = ModelManifest.parse(
    _manifest.readAsStringSync(),
    url: Uri.parse('https://example.com/manifest.json'),
  );
  final package = packages.find(pack.modelId)!;
  final archive = store.archive(package);
  await archive.create(recursive: true);
  await File('${_packs.path}/${package.url.pathSegments.last}')
      .copy(archive.path);
  await store.install(package);
}

/// Đợi [finder] bằng khung hình thật.
Future<void> waitFor(WidgetTester tester, Finder finder) => waitUntil(
  tester,
  () => finder.evaluate().isNotEmpty,
  () => 'Không thấy $finder',
  timeout: const Duration(minutes: 2),
);

Future<void> waitUntil(
  WidgetTester tester,
  bool Function() test,
  String Function() reason, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (!test()) {
    if (DateTime.now().isAfter(end)) fail(reason());
    await tester.pump(const Duration(milliseconds: 20));
  }
}
