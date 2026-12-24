import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

void main() {
  test('không import Flutter hay dart:ui', () async {
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:text_prep/text_prep.dart'),
    );
    final sources = Directory.fromUri(library!.resolve('.'))
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    expect(sources, isNotEmpty);

    final flutterImport = RegExp(
      r'''^\s*(import|export)\s+['"](package:flutter|dart:ui)''',
      multiLine: true,
    );
    final offenders = [
      for (final file in sources)
        if (flutterImport.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(offenders, isEmpty);
  });
}
