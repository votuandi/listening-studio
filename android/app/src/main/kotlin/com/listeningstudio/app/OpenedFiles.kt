package com.listeningstudio.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.util.concurrent.Executors

/**
 * Hàng đợi các tệp được mở bằng app. Phía Dart: lib/core/import/opened_files.dart.
 * Không ghi log lỗi vì thông báo có thể chứa tên tệp.
 */
class OpenedFiles(private val context: Context, messenger: BinaryMessenger) {
    companion object {
        const val ACTION_OPEN_FILE = "com.listeningstudio.app.OPEN_FILE"
    }

    private val channel = MethodChannel(messenger, "listening_studio/opened_files")
    private val pending = ArrayDeque<Uri>()
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "take" -> take((call.arguments as Number).toLong(), result)
                else -> result.notImplemented()
            }
        }
    }

    fun add(intent: Intent) {
        if (intent.action != ACTION_OPEN_FILE) return
        // Mở lại app từ màn đa nhiệm gửi lại intent cũ, tệp đó đã import rồi.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val uri = intent.clipData?.getItemAt(0)?.uri ?: return
        pending.add(uri)
        channel.invokeMethod("opened", null)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    /** Chép tệp kế tiếp vào thư mục tạm; dừng sau [maxBytes] + 1 byte, đủ để Dart biết là quá lớn. */
    private fun take(maxBytes: Long, result: MethodChannel.Result) {
        val uri = pending.removeFirstOrNull()
        if (uri == null) {
            result.success(null)
            return
        }
        worker.execute {
            val file = try {
                mapOf("name" to name(uri), "path" to copy(uri, maxBytes + 1).path)
            } catch (_: Exception) {
                // App kia có thể ném bất kỳ lỗi nào qua ContentProvider.
                null
            }
            main.post {
                if (file == null) result.error("unreadable", null, null) else result.success(file)
            }
        }
    }

    private fun name(uri: Uri): String {
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME)
        val name = context.contentResolver.query(uri, columns, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }
        return name ?: uri.lastPathSegment ?: ""
    }

    private fun copy(uri: Uri, limit: Long): File {
        val file = File.createTempFile("opened", null, context.cacheDir)
        try {
            val input = context.contentResolver.openInputStream(uri)
                ?: throw FileNotFoundException()
            input.use { source ->
                file.outputStream().use { target ->
                    val buffer = ByteArray(64 * 1024)
                    var left = limit
                    while (left > 0) {
                        val read = source.read(buffer, 0, minOf(left, buffer.size.toLong()).toInt())
                        if (read < 0) break
                        target.write(buffer, 0, read)
                        left -= read
                    }
                }
            }
            return file
        } catch (error: Exception) {
            file.delete()
            throw error
        }
    }
}
