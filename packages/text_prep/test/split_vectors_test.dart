@Tags(['vectors'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:text_prep/text_prep.dart';

Future<void> main() async {
  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:text_prep/text_prep.dart'),
  );
  final file = File.fromUri(
    library!.resolve('../../../test/fixtures/text_prep/vectors.json'),
  );
  final vectors = (jsonDecode(file.readAsStringSync()) as List<Object?>)
      .cast<Map<String, Object?>>();

  for (final vector in vectors) {
    final input = vector['input']! as String;
    test(jsonEncode(input), () {
      expect(
        [for (final p in splitParagraphs(input)) ...splitSentences(p)],
        vector['sentences'],
        reason: vector['note'] as String?,
      );
    });
  }
}
