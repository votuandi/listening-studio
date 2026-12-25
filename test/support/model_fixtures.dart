import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/domain/voice_pack.dart';

/// Gói zip nhỏ thay cho model thật.
Uint8List packModel(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return ZipEncoder().encodeBytes(archive);
}

/// Mục manifest khớp với [bytes].
Map<String, Object?> manifestEntry(
  List<int> bytes, {
  VoicePack pack = VoicePack.standard,
  String version = '1',
  String url = 'https://example.com/model.zip',
  String? sha,
  int? unpackedSize,
  int voices = 28,
}) => {
  'id': pack.modelId,
  'version': version,
  'url': url,
  'sha256': sha ?? '${sha256.convert(bytes)}',
  'size': bytes.length,
  'unpacked_size': ?unpackedSize,
  'voices': [
    for (var i = 0; i < voices; i++) {'id': 'voice_$i'},
  ],
};

ModelPackage modelPackage(
  List<int> bytes, {
  String version = '1',
  String? sha,
}) => ModelPackage.fromJson(manifestEntry(bytes, version: version, sha: sha));

String manifestJson(List<Map<String, Object?>> models) =>
    jsonEncode({'models': models});
