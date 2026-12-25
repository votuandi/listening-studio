import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'model_config.dart';

/// Một gói model trong `manifest.json`.
class ModelPackage {
  ModelPackage._({
    required this.id,
    required this.version,
    required this.url,
    required this.sha256,
    required this.size,
    required this.unpackedSize,
    required this.voiceIds,
    required this.json,
  });

  /// Địa chỉ tương đối được tính từ [manifestUrl]. Ném [FormatException] khi
  /// thiếu trường hoặc giá trị không dùng được.
  factory ModelPackage.fromJson(Map<String, Object?> json, {Uri? manifestUrl}) {
    if (json
        case {
          'id': final String id,
          'version': final String version,
          'url': final String url,
          'sha256': final String sha256,
          'size': final int size,
          'voices': final List<Object?> voices,
        }
        when _name.hasMatch(id) &&
            _name.hasMatch(version) &&
            _sha256.hasMatch(sha256) &&
            size > 0) {
      final resolved = manifestUrl?.resolve(url) ?? Uri.parse(url);
      // Chỉ máy chủ thử (manifest đọc qua http) mới được dùng http.
      if (resolved.scheme != 'https' &&
          (manifestUrl != null && resolved.scheme != manifestUrl.scheme)) {
        throw FormatException('package url must be https', url);
      }
      final unpackedSize = json['unpacked_size'];
      return ModelPackage._(
        id: id,
        version: version,
        url: resolved,
        sha256: sha256.toLowerCase(),
        size: size,
        // Model int8 nén được ít, gấp đôi là đủ dư khi manifest không ghi.
        unpackedSize: unpackedSize is int ? unpackedSize : size * 2,
        voiceIds: [
          for (final voice in voices)
            if (voice case {'id': final String id}) id,
        ],
        json: {...json, 'url': '$resolved'},
      );
    }
    throw const FormatException('invalid manifest model');
  }

  /// `id` và `version` thành tên thư mục nên không được chứa dấu phân cách.
  static final _name = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');
  static final _sha256 = RegExp(r'^[0-9a-fA-F]{64}$');

  final String id;
  final String version;
  final Uri url;
  final String sha256;

  /// Dung lượng tệp tải về và dung lượng sau khi giải nén, tính bằng byte.
  final int size;
  final int unpackedSize;
  final List<String> voiceIds;

  /// Nội dung gốc, giữ cả các trường mà lớp này chưa đọc.
  final Map<String, Object?> json;

  /// So từng phần của `version` theo số: 1.10 mới hơn 1.9, 1 bằng 1.0.
  bool isNewerThan(ModelPackage other) {
    final (mine, theirs) = (_parts(version), _parts(other.version));
    for (var i = 0; i < max(mine.length, theirs.length); i++) {
      final a = i < mine.length ? mine[i] : '0';
      final b = i < theirs.length ? theirs[i] : '0';
      final order = switch ((int.tryParse(a), int.tryParse(b))) {
        (final x?, final y?) => x.compareTo(y),
        _ => a.compareTo(b),
      };
      if (order != 0) return order > 0;
    }
    return false;
  }

  static List<String> _parts(String version) => version.split(RegExp('[._-]'));
}

class ModelManifest {
  const ModelManifest(this.models);

  factory ModelManifest.parse(String source, {required Uri url}) {
    if (jsonDecode(source) case {'models': final List<Object?> models}) {
      return ModelManifest([
        for (final model in models)
          if (model is Map<String, Object?>)
            ModelPackage.fromJson(model, manifestUrl: url)
          else
            throw const FormatException('manifest model is not an object'),
      ]);
    }
    throw const FormatException('manifest has no models');
  }

  final List<ModelPackage> models;

  ModelPackage? find(String id) =>
      models.where((model) => model.id == id).firstOrNull;
}

typedef LoadModelManifest = Future<ModelManifest> Function();

/// Địa chỉ manifest của bản build này không dùng được: còn là giá trị giữ chỗ,
/// hoặc không phải https.
class ModelHostException implements Exception {
  const ModelHostException(this.url);

  final Uri url;

  @override
  String toString() => 'ModelHostException: $url';
}

/// Đọc manifest từ [url]. Ném [ModelHostException] khi địa chỉ không dùng được,
/// lỗi khác khi không có mạng, máy chủ lỗi hoặc nội dung sai.
///
/// Chỉ bản debug nhận http, để dùng máy chủ thử. HttpClient của Dart không theo
/// network security config của Android nên phải tự chặn.
Future<ModelManifest> fetchModelManifest(
  Uri url, {
  bool allowHttp = kDebugMode,
}) async {
  bool allowed(Uri uri) =>
      uri.scheme == 'https' || (allowHttp && uri.scheme == 'http');
  if (!allowed(url) || url.host.endsWith('.invalid')) {
    throw ModelHostException(url);
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    Future<String> read() async {
      final response = await (await client.getUrl(url)).close();
      // Máy chủ https không được chuyển hướng sang http.
      if (response.redirects.any((r) => !allowed(url.resolveUri(r.location)))) {
        throw ModelHostException(url);
      }
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: url);
      }
      return utf8.decodeStream(response);
    }

    return ModelManifest.parse(
      await read().timeout(const Duration(seconds: 30)),
      url: url,
    );
  } finally {
    client.close(force: true);
  }
}

/// Đọc manifest từ [modelManifestUrl].
Future<ModelManifest> loadModelManifest() =>
    fetchModelManifest(Uri.parse(modelManifestUrl));

final loadModelManifestProvider = Provider<LoadModelManifest>(
  (ref) => loadModelManifest,
);

/// Manifest để hiển thị dung lượng và số giọng, `null` khi chưa đọc được.
final modelManifestProvider = FutureProvider.autoDispose<ModelManifest?>((
  ref,
) async {
  try {
    return await ref.watch(loadModelManifestProvider)();
  } on Exception {
    return null;
  }
});
