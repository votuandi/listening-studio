import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/core/models/model_config.dart';
import 'package:listening_studio/core/models/model_manifest.dart';
import 'package:listening_studio/domain/voice_pack.dart';

import '../../support/model_fixtures.dart';

final _url = Uri.parse('https://cdn.example.com/v1/manifest.json');

void main() {
  test('đọc đủ các trường, địa chỉ tương đối tính từ manifest', () {
    final manifest = ModelManifest.parse(
      manifestJson([
        manifestEntry([1, 2, 3], url: 'packs/a.zip', unpackedSize: 9),
        manifestEntry([1], pack: VoicePack.light, voices: 8),
      ]),
      url: _url,
    );
    final package = manifest.find(VoicePack.standard.modelId)!;
    expect(package.version, '1');
    expect('${package.url}', 'https://cdn.example.com/v1/packs/a.zip');
    expect(package.size, 3);
    expect(package.unpackedSize, 9);
    expect(package.voiceIds, hasLength(28));
    // Không ghi dung lượng sau giải nén thì ước lượng gấp đôi.
    expect(manifest.find(VoicePack.light.modelId)!.unpackedSize, 2);
    expect(manifest.find('khác'), isNull);
  });

  test('từ chối mục thiếu trường hoặc không an toàn', () {
    for (final (name, change) in <(String, Map<String, Object?>)>[
      ('id thoát khỏi thư mục', {'id': '../x'}),
      ('version thoát khỏi thư mục', {'version': '..'}),
      ('sha256 ngắn', {'sha256': 'abc'}),
      ('dung lượng bằng 0', {'size': 0}),
      ('thiếu voices', {'voices': null}),
      ('không phải https', {'url': 'http://example.com/a.zip'}),
    ]) {
      final json = manifestJson([
        {
          ...manifestEntry([1]),
          ...change,
        },
      ]);
      expect(
        () => ModelManifest.parse(json, url: _url),
        throwsFormatException,
        reason: name,
      );
    }
    for (final json in ['[]', '{}', '{"models": [1]}', 'x']) {
      expect(
        () => ModelManifest.parse(json, url: _url),
        throwsFormatException,
        reason: json,
      );
    }
  });

  test('tải manifest từ máy chủ, báo lỗi khi máy chủ trả mã lỗi', () async {
    // Test này nối mạng thật tới máy chủ trong tiến trình.
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      if (request.uri.path == '/manifest.json') {
        request.response.add(
          utf8.encode(
            manifestJson([
              manifestEntry([1]),
            ]),
          ),
        );
      } else {
        request.response.statusCode = 503;
      }
      request.response.close();
    });
    final base = Uri.parse('http://127.0.0.1:${server.port}/');
    final manifest = await fetchModelManifest(base.resolve('manifest.json'));
    expect(manifest.models, hasLength(1));
    await expectLater(
      fetchModelManifest(base.resolve('khác')),
      throwsA(isA<HttpException>()),
    );
  });

  test('từ chối địa chỉ giữ chỗ, và http ở bản phát hành', () async {
    for (final (url, allowHttp) in [
      (modelManifestUrl, true),
      (modelManifestUrl, false),
      ('http://127.0.0.1:1/manifest.json', false),
      ('ftp://example.com/manifest.json', true),
    ]) {
      await expectLater(
        fetchModelManifest(Uri.parse(url), allowHttp: allowHttp),
        throwsA(isA<ModelHostException>()),
        reason: '$url, allowHttp: $allowHttp',
      );
    }
  });

  test('phiên bản so theo số, không theo chữ', () {
    ModelPackage at(String version) => modelPackage([1], version: version);
    for (final (newer, older) in [
      ('2', '1'),
      ('10', '9'),
      ('1.1', '1'),
      ('1.10', '1.9'),
      ('1.0.1', '1.0'),
    ]) {
      expect(at(newer).isNewerThan(at(older)), isTrue, reason: '$newer $older');
      expect(
        at(older).isNewerThan(at(newer)),
        isFalse,
        reason: '$older $newer',
      );
    }
    for (final same in ['1', '1.0']) {
      expect(at(same).isNewerThan(at('1')), isFalse);
    }
  });
}
