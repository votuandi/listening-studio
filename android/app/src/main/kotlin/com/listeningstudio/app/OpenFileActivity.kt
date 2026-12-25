package com.listeningstudio.app

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.os.Bundle

/**
 * Nhận "Mở bằng" từ app khác rồi chuyển tệp cho MainActivity. Nếu MainActivity tự nhận, Android
 * sẽ tạo thêm một MainActivity trong task của app kia: hai Flutter engine cùng ghi một DB.
 */
class OpenFileActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = intent.data
        if (intent.action == Intent.ACTION_VIEW && uri != null && OpenedFiles.open(this, uri)) {
            val open = Intent(this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            // Chỉ để quyền đọc còn hiệu lực sau khi màn này đóng; MainActivity không đọc clipData.
            open.clipData = ClipData.newRawUri(null, uri)
            try {
                startActivity(Intent(open).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
            } catch (_: SecurityException) {
                // App kia không cấp quyền đọc: vẫn mở app để báo không đọc được tệp.
                startActivity(open)
            }
        }
        finish()
    }
}
