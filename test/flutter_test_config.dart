import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Test đo bố cục bằng đúng font của app thay cho font ô vuông mặc định, và
/// test treo báo lỗi sau 30 giây thay vì 10 phút.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is AutomatedTestWidgetsFlutterBinding) {
    binding.defaultTestTimeout = const Timeout(Duration(seconds: 30));
  }
  // Mỗi test mở một DB riêng nên cảnh báo này không áp dụng.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  await _loadFont('Baloo 2', ['Baloo2']);
  await _loadFont('Be Vietnam Pro', [
    'BeVietnamPro-Regular',
    'BeVietnamPro-Medium',
    'BeVietnamPro-SemiBold',
    'BeVietnamPro-Bold',
  ]);
  await testMain();
}

Future<void> _loadFont(String family, List<String> files) {
  final loader = FontLoader(family);
  for (final file in files) {
    final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  return loader.load();
}
