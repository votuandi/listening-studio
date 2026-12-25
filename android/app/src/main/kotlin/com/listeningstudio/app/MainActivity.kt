package com.listeningstudio.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Phía Dart: lib/core/device/device_storage.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "listening_studio/storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // usableSpace trả 0 khi đường dẫn không tồn tại.
                    "freeBytes" -> {
                        val directory = File(call.arguments as String)
                        result.success(if (directory.exists()) directory.usableSpace else null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
