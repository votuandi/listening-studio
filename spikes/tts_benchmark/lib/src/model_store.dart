/// Chép model đóng gói trong APK/IPA ra đĩa vì sherpa-onnx cần đường dẫn tệp.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

const _assets = 'assets/models';

class ModelStore {
  const ModelStore(this.root, this.bundle);
  final Directory root;
  final AssetBundle bundle;

  String dirOf(TtsModelSpec spec) => '${root.path}/${spec.id}';

  /// Trả về các model có trong bản cài, đã nằm đủ trên đĩa.
  Future<List<TtsModelSpec>> prepare() async {
    final Map<String, dynamic> index;
    try {
      index = jsonDecode(
        await bundle.loadString('$_assets/index.json'),
      ) as Map<String, dynamic>;
    } on FlutterError {
      return const []; // Build thiếu bước tool/fetch_models.py.
    }
    final ready = <TtsModelSpec>[];
    for (final spec in benchmarkModels) {
      final files = index[spec.id] as List?;
      if (files == null) continue;
      for (final file in files.cast<Map<String, dynamic>>()) {
        await _copy(spec, file);
      }
      ready.add(spec);
    }
    return ready;
  }

  Future<void> _copy(TtsModelSpec spec, Map<String, dynamic> file) async {
    final target = File('${dirOf(spec)}/${file['name']}');
    final size = file['size'] as int;
    if (target.existsSync() && target.lengthSync() == size) return;
    await target.parent.create(recursive: true);
    final out = await target.open(mode: FileMode.write);
    try {
      for (final chunk in (file['chunks'] as List).cast<String>()) {
        final data = await bundle.load('$_assets/$chunk');
        await out.writeFrom(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
    } finally {
      await out.close();
    }
  }
}
