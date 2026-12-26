package com.listeningstudio.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Parcelable
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.widget.Toast
import java.io.FileNotFoundException
import kotlin.concurrent.thread

/**
 * Mục "Lưu vào Tệp" trong share sheet, vì Android không có sẵn: mở trình lưu của hệ thống rồi chép
 * tệp đang chia sẻ vào nơi giáo viên chọn. Trình lưu tự hỏi khi trùng tên và không cần quyền bộ nhớ.
 */
class SaveFileActivity : Activity() {
    companion object {
        private const val PICK_TARGET = 1

        /** Thêm mục này vào share sheet [chooser] khi nó gửi đúng một tệp. */
        fun addTo(chooser: Intent, context: Context) {
            if (chooser.action != Intent.ACTION_CHOOSER) return
            @Suppress("DEPRECATION")
            val send = chooser.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
            if (send.action != Intent.ACTION_SEND) return
            @Suppress("DEPRECATION")
            val file = send.getParcelableExtra<Uri>(Intent.EXTRA_STREAM) ?: return
            val save = Intent(context, SaveFileActivity::class.java)
                .setAction(Intent.ACTION_SEND)
                .setDataAndType(file, send.type)
            save.clipData = ClipData.newRawUri(null, file)
            chooser.putExtra(Intent.EXTRA_INITIAL_INTENTS, arrayOf<Parcelable>(save))
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Màn được dựng lại thì trình lưu vẫn đang mở.
        if (savedInstanceState != null) return
        val source = intent.data ?: return finish()
        val create = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(intent.type)
            .putExtra(Intent.EXTRA_TITLE, name(source))
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(create, PICK_TARGET)
        } catch (_: ActivityNotFoundException) {
            done(R.string.save_file_failed)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val source = intent.data
        val target = data?.data
        if (resultCode != RESULT_OK || source == null || target == null) return finish()
        thread {
            val saved = copy(source, target)
            runOnUiThread { done(if (saved) R.string.save_file_done else R.string.save_file_failed) }
        }
    }

    private fun name(file: Uri): String? =
        contentResolver.query(file, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }

    /** Không ghi log lỗi vì thông báo có thể chứa tên tệp. */
    private fun copy(source: Uri, target: Uri): Boolean {
        var opened = false
        try {
            val input = contentResolver.openInputStream(source) ?: throw FileNotFoundException()
            input.use {
                val output = contentResolver.openOutputStream(target, "wt")
                    ?: throw FileNotFoundException()
                opened = true
                output.use { input.copyTo(output) }
            }
            return true
        } catch (_: Exception) {
            // Hết chỗ giữa chừng: không để lại tệp hỏng hay tệp rỗng trình lưu vừa tạo. Chưa mở
            // được tệp cũ có chữ thì chưa đụng tới nó.
            if (opened || isEmpty(target)) {
                try {
                    DocumentsContract.deleteDocument(contentResolver, target)
                } catch (_: Exception) {
                    // Nơi lưu không cho xoá.
                }
            }
            return false
        }
    }

    private fun isEmpty(file: Uri): Boolean = try {
        contentResolver.openAssetFileDescriptor(file, "r")?.use { it.length == 0L } ?: false
    } catch (_: Exception) {
        false
    }

    private fun done(message: Int) {
        Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show()
        finish()
    }
}
