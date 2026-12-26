package com.listeningstudio.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Giữ tiến trình chạy trong lúc tạo bài nghe ở nền và hiện tiến độ. Việc tạo nằm bên Dart
 * (lib/core/render), nên dịch vụ không sống lâu hơn engine Flutter và không tự khởi động lại.
 */
class RenderService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = this
        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "listening_studio:render")
            .apply { setReferenceCounted(false) }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = progress
        if (notification == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            when {
                Build.VERSION.SDK_INT >= 35 -> startForeground(
                    PROGRESS_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING)
                Build.VERSION.SDK_INT >= 29 -> startForeground(
                    PROGRESS_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
                else -> startForeground(PROGRESS_ID, notification)
            }
            keepAwake()
        } catch (_: RuntimeException) {
            // App đã ra nền trước khi dịch vụ kịp chạy, hoặc hết hạn mức 6 giờ mỗi ngày.
            stopSelf()
        }
        return START_NOT_STICKY
    }

    /** Có hạn để không giữ CPU mãi nếu phía Dart ngừng cập nhật. */
    private fun keepAwake() {
        wakeLock?.acquire(WAKE_LOCK_MS)
    }

    /** Hết hạn mức 6 giờ của Android 15. Không dừng ngay thì hệ thống báo app lỗi. */
    override fun onTimeout(startId: Int, fgsType: Int) = stopSelf()

    /** Vuốt app khỏi màn đa nhiệm thì engine Flutter bị huỷ, việc tạo dừng theo. */
    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    override fun onDestroy() {
        wakeLock?.release()
        running = null
        super.onDestroy()
    }

    companion object {
        private const val PROGRESS_ID = 2300
        private const val PROGRESS_CHANNEL = "render_progress"
        private const val RESULT_CHANNEL = "render_result"
        private const val RESULT_TAG = "render_result"
        private const val WAKE_LOCK_MS = 10 * 60 * 1000L

        private var running: RenderService? = null
        private var progress: Notification? = null

        /** Đang tạo bài, dù dịch vụ có chạy được hay không. */
        val isActive get() = progress != null

        fun register(context: Context, messenger: BinaryMessenger) {
            // Phía Dart: lib/core/render/render_service.dart.
            MethodChannel(messenger, "listening_studio/render").setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        show(
                            context,
                            call.argument<String>("title")!!,
                            call.argument<String>("text")!!,
                            call.argument<Int>("percent")!!,
                        )
                        result.success(null)
                    }
                    "announce" -> {
                        announce(
                            context,
                            call.argument<Int>("id")!!,
                            call.argument<String>("title")!!,
                        )
                        result.success(null)
                    }
                    "stop" -> {
                        stop(context)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        fun stop(context: Context) {
            progress = null
            context.stopService(Intent(context, RenderService::class.java))
        }

        private fun show(context: Context, title: String, text: String, percent: Int) {
            val notification = builder(
                context, PROGRESS_CHANNEL, R.string.render_progress_channel,
                NotificationManager.IMPORTANCE_LOW,
            )
                .setContentTitle(title)
                .setContentText(text)
                .setProgress(100, percent, false)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_PROGRESS)
                .apply {
                    // Không thì Android 12 trở lên chờ 10 giây mới hiện.
                    if (Build.VERSION.SDK_INT >= 31) {
                        setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
                    }
                }
                .build()
            progress = notification
            val service = running
            if (service != null) {
                manager(context).notify(PROGRESS_ID, notification)
                service.keepAwake()
                return
            }
            try {
                // Không dùng startForegroundService: dừng trước khi dịch vụ kịp chạy sẽ làm sập
                // app. Lúc bắt đầu app luôn đang mở nên startService là đủ.
                context.startService(Intent(context, RenderService::class.java))
            } catch (_: IllegalStateException) {
                // App đang ở nền: vẫn tạo tiếp cho đến khi hệ thống tạm dừng app.
            }
        }

        private fun announce(context: Context, id: Int, title: String) {
            val notification = builder(
                context, RESULT_CHANNEL, R.string.render_result_channel,
                NotificationManager.IMPORTANCE_DEFAULT,
            )
                .setContentTitle(title)
                .setAutoCancel(true)
                .build()
            manager(context).notify(RESULT_TAG, id, notification)
        }

        private fun builder(
            context: Context,
            channel: String,
            channelName: Int,
            importance: Int,
        ): Notification.Builder {
            val builder = if (Build.VERSION.SDK_INT >= 26) {
                manager(context).createNotificationChannel(
                    NotificationChannel(channel, context.getString(channelName), importance))
                Notification.Builder(context, channel)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            // Như chạm vào biểu tượng app: trở lại đúng màn đang mở.
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            return builder
                .setSmallIcon(R.drawable.ic_notification)
                .setContentIntent(
                    PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
        }

        private fun manager(context: Context) =
            context.getSystemService(NotificationManager::class.java)
    }
}
