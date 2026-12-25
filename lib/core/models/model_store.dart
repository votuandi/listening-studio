import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../domain/voice_pack.dart';
import '../device/device_storage.dart';
import 'model_manifest.dart';

/// Tệp tải về không khớp SHA256 hoặc không giải nén được.
class ModelCorruptedException implements Exception {
  const ModelCorruptedException();
}

/// Yêu cầu tải đang dở, lưu lại để tiếp tục ở lần mở app sau.
class DownloadRequest {
  const DownloadRequest(
    this.pack, {
    required this.allowMobile,
    this.paused = false,
    this.progress = 0,
    this.package,
    this.taskId,
  });

  final VoicePack pack;

  /// Giáo viên đã đồng ý tải bằng dữ liệu di động.
  final bool allowMobile;

  /// Giáo viên tự bấm tạm dừng.
  final bool paused;

  /// Tiến độ ở lần ghi gần nhất, để mở lại app là thấy ngay.
  final double progress;

  /// Gói đang tải và mã tác vụ, có sau khi đọc được manifest.
  final ModelPackage? package;
  final String? taskId;

  DownloadRequest copyWith({
    bool? allowMobile,
    bool? paused,
    double? progress,
    ModelPackage? package,
    String? taskId,
  }) => DownloadRequest(
    pack,
    allowMobile: allowMobile ?? this.allowMobile,
    paused: paused ?? this.paused,
    progress: progress ?? this.progress,
    package: package ?? this.package,
    taskId: taskId ?? this.taskId,
  );
}

/// Thư mục model trong Application Support:
///
/// ```text
/// request.json                 yêu cầu tải đang dở
/// partial/                     tệp tải dở (Android)
/// downloads/<id>-<version>.zip tệp đã tải đủ, chờ kiểm và giải nén
/// installed/<id>/<version>/    gói dùng được; package.json ghi sau cùng khi
///                              cài và xoá trước tiên khi gỡ
/// default                      gói mặc định
/// ```
class ModelStore {
  ModelStore(this.root, this._storage);

  /// Tên của [root], luôn nằm ngay trong Application Support.
  static const directoryName = 'models';
  static const downloadsName = 'downloads';
  static const _packageFile = 'package.json';

  final Directory root;
  final DeviceStorage _storage;

  Directory get partial => Directory(p.join(root.path, 'partial'));
  Directory get _downloads => Directory(p.join(root.path, downloadsName));
  Directory get _installed => Directory(p.join(root.path, 'installed'));
  File get _request => File(p.join(root.path, 'request.json'));
  File get _default => File(p.join(root.path, 'default'));

  static String archiveName(ModelPackage package) =>
      '${package.id}-${package.version}.zip';

  File archive(ModelPackage package) =>
      File(p.join(_downloads.path, archiveName(package)));

  /// Nơi chứa model của [package] sau khi cài.
  Directory directory(ModelPackage package) =>
      Directory(p.join(_installed.path, package.id, package.version));

  Future<void> prepare() async {
    await root.create(recursive: true);
    await _storage.excludeFromBackup(root.path);
  }

  Future<int?> freeBytes() => _storage.freeBytes(root.path);

  Future<List<ModelPackage>> installed() async {
    if (!await _installed.exists()) return const [];
    final packages = <ModelPackage>[];
    await for (final file in _installed.list(recursive: true)) {
      // Thư mục đang giải nén dở có đuôi .partial.
      if (file is! File ||
          p.basename(file.path) != _packageFile ||
          p.split(p.relative(file.path, from: _installed.path)).length != 3 ||
          file.parent.path.endsWith('.partial')) {
        continue;
      }
      try {
        packages.add(ModelPackage.fromJson(_decode(await file.readAsString())));
      } on FormatException {
        // Gói hỏng coi như chưa cài.
      }
    }
    return packages;
  }

  /// Số byte [package] đang chiếm trên máy.
  Future<int> size(ModelPackage package) => directorySize(directory(package));

  /// Dọn phần còn lại của lần cài hoặc gỡ bị ngắt giữa chừng. Chỉ gọi khi mở
  /// app, lúc chưa có gì đang cài.
  Future<void> clearLeftovers() async {
    if (!await _installed.exists()) return;
    await for (final model in _installed.list()) {
      if (model is! Directory) continue;
      await for (final version in model.list()) {
        final marker = File(p.join(version.path, _packageFile));
        if (version.path.endsWith('.partial') || !await marker.exists()) {
          await _deleteIfExists(version);
        }
      }
    }
  }

  /// Gỡ mọi phiên bản của model [id]. Gói rời khỏi [installed] ngay; tệp của nó
  /// chỉ bị xoá sau khi [beforeDelete] xong, để model đang nạp dở không mất tệp.
  Future<void> uninstall(
    String id, {
    required Future<void> Function() beforeDelete,
  }) async {
    final directory = Directory(p.join(_installed.path, id));
    if (!await directory.exists()) return;
    await _retire(await directory.list().toList(), beforeDelete);
    await _deleteIfExists(directory);
  }

  static Future<void> _retire(
    List<FileSystemEntity> versions,
    Future<void> Function() beforeDelete,
  ) async {
    if (versions.isEmpty) return;
    for (final version in versions) {
      await _deleteIfExists(File(p.join(version.path, _packageFile)));
    }
    await beforeDelete();
    for (final version in versions) {
      await _deleteIfExists(version);
    }
  }

  VoicePack? readDefault() {
    try {
      return VoicePack.values.asNameMap()[_default.readAsStringSync()];
    } on FileSystemException {
      return null;
    }
  }

  void writeDefault(VoicePack? pack) {
    try {
      if (pack != null) {
        _default.writeAsStringSync(pack.name, flush: true);
      } else if (_default.existsSync()) {
        _default.deleteSync();
      }
    } on FileSystemException {
      // Máy hết chỗ: lựa chọn vẫn dùng được đến khi đóng app.
    }
  }

  /// Kiểm SHA256 rồi giải nén tệp đã tải, thay bản cũ của cùng model; tệp bản cũ
  /// chỉ bị xoá sau khi [beforeDelete] xong. Ném [ModelCorruptedException] và
  /// xoá tệp khi tệp hỏng.
  Future<void> install(
    ModelPackage package, {
    Future<void> Function()? beforeDelete,
  }) async {
    final source = archive(package);
    final target = directory(package);
    final temporary = Directory('${target.path}.partial');
    if (await temporary.exists()) await temporary.delete(recursive: true);
    try {
      final (from, to, sha256) = (source.path, temporary.path, package.sha256);
      await Isolate.run(() => _verifyAndExtract(from, to, sha256));
      await File(p.join(temporary.path, _packageFile))
          .writeAsString(jsonEncode(package.json), flush: true);
      if (await target.exists()) await target.delete(recursive: true);
      await temporary.rename(target.path);
    } on ModelCorruptedException {
      await _deleteIfExists(temporary);
      await _deleteIfExists(source);
      rethrow;
    } on FileSystemException {
      // Thường do hết chỗ. Giữ tệp đã tải để thử lại không phải tải lại.
      await _deleteIfExists(temporary);
      rethrow;
    }
    await _retire([
      await for (final other in target.parent.list())
        if (other.path != target.path) other,
    ], beforeDelete ?? () async {});
    // Sau cùng, để app bị tắt giữa chừng thì lần mở sau cài lại từ tệp này.
    await _deleteIfExists(source);
  }

  DownloadRequest? readRequest() {
    try {
      if (!_request.existsSync()) return null;
      final json = _decode(_request.readAsStringSync());
      final pack = VoicePack.values.asNameMap()[json['pack']];
      if (pack == null) return null;
      final package = json['package'];
      return DownloadRequest(
        pack,
        allowMobile: json['allow_mobile'] == true,
        paused: json['paused'] == true,
        progress: switch (json['progress']) {
          final num value => value.clamp(0, 1).toDouble(),
          _ => 0,
        },
        package: package is Map<String, Object?>
            ? ModelPackage.fromJson(package)
            : null,
        taskId: json['task_id'] as String?,
      );
    } on FormatException {
      return null;
    }
  }

  /// Ghi đồng bộ để các lần ghi liên tiếp không chồng nhau; tệp chỉ vài KB.
  void writeRequest(DownloadRequest request) {
    final json = jsonEncode({
      'pack': request.pack.name,
      'allow_mobile': request.allowMobile,
      'paused': request.paused,
      'progress': request.progress,
      'package': ?request.package?.json,
      'task_id': ?request.taskId,
    });
    try {
      _request.writeAsStringSync(json, flush: true);
    } on FileSystemException {
      // Máy hết chỗ: vẫn tải được, chỉ không nối tiếp qua lần mở app sau.
    }
  }

  void clearRequest() {
    if (_request.existsSync()) _request.deleteSync();
  }

  /// Xoá mọi phần tải dở. Chỉ gọi khi không còn tác vụ tải nào.
  Future<void> clearDownloads() async {
    await _deleteIfExists(partial);
    await _deleteIfExists(_downloads);
  }

  static Map<String, Object?> _decode(String source) =>
      switch (jsonDecode(source)) {
        final Map<String, Object?> json => json,
        _ => throw const FormatException('not a JSON object'),
      };

  static Future<void> _deleteIfExists(FileSystemEntity entity) async {
    try {
      await entity.delete(recursive: true);
    } on PathNotFoundException {
      // Đã không còn.
    }
  }
}

/// Chạy trong isolate riêng vì gói nặng hơn 100 MB.
Future<void> _verifyAndExtract(String from, String to, String expected) async {
  final digest = await sha256.bind(File(from).openRead()).first;
  if ('$digest' != expected) throw const ModelCorruptedException();

  final input = InputFileStream(from);
  try {
    final archive = ZipDecoder().decodeStream(input);
    if (archive.isEmpty) throw const ModelCorruptedException();
    for (final entry in archive) {
      final path = p.normalize(p.join(to, entry.name));
      if (entry.isSymbolicLink || !p.isWithin(to, path)) {
        throw const ModelCorruptedException();
      }
      if (entry.isDirectory) continue;
      await Directory(p.dirname(path)).create(recursive: true);
      final output = OutputFileStream(path);
      try {
        entry.writeContent(output);
      } finally {
        await output.close();
      }
    }
  } on FileSystemException {
    rethrow;
  } on ModelCorruptedException {
    rethrow;
  } on Object {
    // SHA256 khớp mà zip vẫn không đọc được: gói trên máy chủ sai định dạng.
    throw const ModelCorruptedException();
  } finally {
    await input.close();
  }
}
