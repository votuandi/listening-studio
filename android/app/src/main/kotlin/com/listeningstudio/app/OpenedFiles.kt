package com.listeningstudio.app

import android.content.ContentResolver
import android.content.Context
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
    /**
     * Hàng đợi dùng chung trong tiến trình. Tệp không đi qua intent của MainActivity vì màn đó mở
     * cho mọi app gọi thẳng, và Android gửi lại intent cũ khi mở từ màn đa nhiệm.
     */
    companion object {
        private val pending = ArrayDeque<Uri>()
        private var current: OpenedFiles? = null

        /** Trả về false khi [uri] không phải tệp do app khác chia sẻ. */
        fun open(context: Context, uri: Uri): Boolean {
            if (!isShared(context, uri)) return false
            pending.add(uri)
            current?.channel?.invokeMethod("opened", null)
            return true
        }

        /**
         * Chỉ nhận content:// của app khác. App đọc được mọi tệp của chính nó, nên nhận file://
         * hay provider của mình là để app ngoài chỉ vào dữ liệu nội bộ.
         */
        private fun isShared(context: Context, uri: Uri): Boolean {
            if (uri.scheme != ContentResolver.SCHEME_CONTENT) return false
            // Android bỏ phần "<user>@" ở đầu khi tìm provider.
            val authority = uri.authority?.substringAfterLast('@') ?: return false
            // Provider của app khác có thể không thấy được (null); của chính app thì luôn thấy.
            val provider = context.packageManager.resolveContentProvider(authority, 0)
            return provider?.packageName != context.packageName
        }
    }

    private val channel = MethodChannel(messenger, "listening_studio/opened_files")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        current = this
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "take" -> take((call.arguments as Number).toLong(), result)
                else -> result.notImplemented()
            }
        }
        // Màn hình mở lại trên engine cũ thì Dart không tự hỏi lần nữa.
        if (pending.isNotEmpty()) channel.invokeMethod("opened", null)
    }

    fun close() {
        if (current === this) current = null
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
