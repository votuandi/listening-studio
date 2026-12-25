package com.listeningstudio.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var openedFiles: OpenedFiles? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Hệ điều hành dựng lại màn hình thì intent là cái cũ.
        if (savedInstanceState == null) openedFiles?.add(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        openedFiles?.add(intent)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        openedFiles?.close()
        openedFiles = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        openedFiles = OpenedFiles(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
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
