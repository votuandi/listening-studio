import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'import_file.dart';
import 'passage_import.dart';

/// Các tệp được mở bằng app từ app khác, kể cả tệp làm app khởi động.
final openedFilesProvider = Provider<Stream<ImportFile>>(
  (ref) => _nativeOpenedFiles(),
);

/// Mã native: `OpenedFiles.kt` và `AppDelegate.swift`. Native giữ hàng đợi vì
/// tệp có thể tới trước khi Dart chạy; mỗi lần `take` lấy ra một tệp.
Stream<ImportFile> _nativeOpenedFiles() {
  const channel = MethodChannel('listening_studio/opened_files');
  late final StreamController<ImportFile> controller;

  Future<void> takeAll() async {
    while (true) {
      try {
        final file = await channel.invokeMapMethod<String, String>(
          'take',
          maxImportBytes,
        );
        if (file == null) return;
        controller.add(ImportFile(path: file['path']!, name: file['name']!));
      } on PlatformException {
        controller.addError(const ImportException(ImportFailure.unreadable));
      } on MissingPluginException {
        return;
      }
    }
  }

  controller = StreamController(
    onListen: () {
      channel.setMethodCallHandler((_) => takeAll());
      unawaited(takeAll());
    },
    onCancel: () {
      channel.setMethodCallHandler(null);
      unawaited(controller.close());
    },
  );
  return controller.stream;
}
