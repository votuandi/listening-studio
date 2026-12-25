// Đóng gói hai model thành zip và manifest.json theo docs/model-manifest.md.
//
//   python3 spikes/tts_benchmark/tool/fetch_models.py   # tải model gốc một lần
//   fvm dart run tool/pack_models.dart [thư mục unpacked] [thư mục ra]
//
// Chỉ lấy đúng các tệp được phép phân phối, không có espeak-ng-data hay từ điển
// bị loại trong docs/licenses.md. Kết quả nằm trong build/, không commit.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:listening_studio/core/tts/tts_voices.dart';
import 'package:listening_studio/domain/voice_pack.dart';

const _version = '1';
const _files = ['model.int8.onnx', 'voices.bin', 'tokens.txt', 'LICENSE'];

/// Tên gói gốc trong release `tts-models` của sherpa-onnx.
String _original(VoicePack pack) => switch (pack) {
  VoicePack.standard => 'kokoro-int8-multi-lang-v1_0',
  VoicePack.light => 'kitten-nano-en-v0_8-int8',
};

void main(List<String> args) {
  final source =
      args.elementAtOrNull(0) ??
      '${Platform.environment['HOME']}/.cache/ls-spike-models/unpacked';
  final out = Directory(args.elementAtOrNull(1) ?? 'build/model_packs')
    ..createSync(recursive: true);
  final models = <Map<String, Object?>>[];
  for (final pack in VoicePack.values) {
    final archive = Archive();
    var unpacked = 0;
    for (final name in _files) {
      final bytes = File('$source/${_original(pack)}/$name').readAsBytesSync();
      unpacked += bytes.length;
      archive.addFile(ArchiveFile.bytes(name, bytes));
    }
    // Ngày cố định để đóng gói lại ra cùng SHA256.
    final zip = ZipEncoder().encodeBytes(archive, modified: DateTime(2026));
    final name = '${pack.modelId}-$_version.zip';
    File('${out.path}/$name').writeAsBytesSync(zip);
    final voices = ttsVoices.where((voice) => voice.pack == pack);
    models.add({
      'id': pack.modelId,
      'version': _version,
      'url': name,
      'sha256': '${sha256.convert(zip)}',
      'size': zip.length,
      'unpacked_size': unpacked,
      'voices': [
        for (final voice in voices) {'id': voice.id},
      ],
    });
    stdout.writeln(
      '$name: ${zip.length ~/ bytesPerMb} MB, ${voices.length} giọng',
    );
  }
  File('${out.path}/manifest.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'models': models})}\n',
  );
}
