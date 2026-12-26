package com.listeningstudio.app

import android.content.Context
import android.content.Intent
import android.os.Bundle
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var openedFiles: OpenedFiles? = null

    /**
     * Dịch vụ phát bài nghe (audio_service) phải dùng chung engine với màn hình. Engine đóng cùng
     * dịch vụ, sau khi màn hình đóng.
     */
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        AudioServicePlugin.getFlutterEngine(context)

    /** share_plus mở share sheet qua đây. */
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        SaveFileActivity.addTo(intent, this)
        @Suppress("DEPRECATION")
        super.startActivityForResult(intent, requestCode, options)
    }

    /** Bấm Back ở màn đầu trong lúc tạo bài: ra nền thay vì đóng app và bỏ dở bài. */
    override fun popSystemNavigator(): Boolean =
        RenderService.isActive && moveTaskToBack(true)

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        openedFiles?.close()
        openedFiles = null
        // Việc tạo bài nằm trong engine này.
        RenderService.stop(applicationContext)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        openedFiles = OpenedFiles(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        RenderService.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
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
