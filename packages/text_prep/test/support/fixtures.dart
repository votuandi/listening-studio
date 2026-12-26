import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:text_prep/text_prep.dart';

/// Đường dẫn tính từ gốc repo, chạy được từ mọi thư mục.
Future<File> repoFile(String path) async {
  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:text_prep/text_prep.dart'),
  );
  return File.fromUri(library!.resolve('../../../$path'));
}

/// Bản CMUdict app đóng gói.
Future<G2p> loadG2p() async {
  final file = await repoFile('assets/g2p/cmudict.dict.gz');
  return G2p.parse(utf8.decode(gzip.decode(file.readAsBytesSync())));
}

typedef Vector = ({
  String input,
  List<String> sentences,
  List<String> spoken,
  List<String> unknown,
  String? note,
});

Future<List<Vector>> loadVectors() async {
  final file = await repoFile('test/fixtures/text_prep/vectors.json');
  return [
    for (final vector in (jsonDecode(
      file.readAsStringSync(),
    ) as List<Object?>).cast<Map<String, Object?>>())
      (
        input: vector['input']! as String,
        sentences: (vector['sentences']! as List<Object?>).cast<String>(),
        spoken: (vector['spoken']! as List<Object?>).cast<String>(),
        unknown: ((vector['unknown'] as List<Object?>?) ?? const [])
            .cast<String>(),
        note: vector['note'] as String?,
      ),
  ];
}
