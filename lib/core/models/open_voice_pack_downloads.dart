import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../device/device_storage.dart';
import '../device/network.dart';
import 'model_download_service.dart';
import 'model_manifest.dart';
import 'model_store.dart';
import 'model_transfer.dart';

/// Thư mục model thật của app.
Future<ModelStore> openModelStore() async {
  final support = await getApplicationSupportDirectory();
  return ModelStore(
    Directory(p.join(support.path, ModelStore.directoryName)),
    const NativeDeviceStorage(),
  );
}

/// Mở trình tải gói giọng thật của app.
Future<ModelDownloadService> openVoicePackDownloads({
  required TransferLabels labels,
  required LoadModelManifest loadManifest,
}) async {
  final store = await openModelStore();
  final service = ModelDownloadService(
    store: store,
    transfer: BackgroundModelTransfer(store, labels),
    network: DeviceNetworkMonitor(),
    loadManifest: loadManifest,
  );
  await service.open();
  return service;
}
