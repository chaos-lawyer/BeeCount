package com.tntlikely.beecount

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.core.view.WindowCompat
import java.io.File
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterFragmentActivity() {
    private val CHANNEL = "notification_channel"
    private val SCREENSHOT_CHANNEL = "com.tntlikely.beecount/screenshot"
    private val LOGGER_CHANNEL = "com.beecount.logger"
    private val SHARE_CHANNEL = "com.tntlikely.beecount/share"
    private val AI_TASK_BG_CHANNEL = "com.tntlikely.beecount/ai_task_bg"

    private var screenshotObserver: ScreenshotObserver? = null
    private var statementChannel: MethodChannel? = null
    private var taskChannel: MethodChannel? = null

    // The Activity keeps its last Intent when resumed from Recents. Track
    // only this entry, including external picker results and cancellations.
    private var hasEntryTarget = false
    // Only a successful Back at the Flutter root arms the next entry.
    // Home, Recents and launcher intents alone must preserve the current page.
    private var exitedByBack = false
    private var addedSecureFlag = false
    // Returning from the wallet should show the pending sample in the
    // editor, even when "open recording on launch" is enabled.
    internal var awaitingPageSample = false
    internal var consumePickerReturn: () -> Boolean = { false }

    private fun hasTarget(intent: Intent): Boolean {
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return false
        return (intent.action != null && intent.action != Intent.ACTION_MAIN) ||
            intent.data != null || intent.getBooleanExtra("from_notification", false) ||
            intent.getBooleanExtra("from_notification_click", false)
    }

    override fun onStop() {
        hasEntryTarget = false
        super.onStop()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        hasEntryTarget = true
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onSaveInstanceState(outState: android.os.Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean("beecount.exitedByBack", exitedByBack)
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // A task restored after process death is still a task switch unless
        // the user actually left it via Back. Cold entry is handled in Dart.
        val restoringTask = savedInstanceState != null ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        hasEntryTarget = hasTarget(intent) ||
            (restoringTask && savedInstanceState?.getBoolean("beecount.exitedByBack") != true)
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        handleNotificationIntent(intent)
        handleSharedImage(intent)
        // 旧版的下载进度通知可能是常驻通知。只移除已停用的渠道，保留记账提醒与 AI 任务。
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (manager.getNotificationChannel("update_download") != null) {
                    manager.deleteNotificationChannel("update_download")
                }
            } catch (e: Exception) {
                LoggerPlugin.warning("MainActivity", "清理旧版下载通知失败: ${e.message}")
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        if (hasTarget(intent)) {
            hasEntryTarget = true
        }
        super.onNewIntent(intent)
        setIntent(intent) // 重要：更新当前intent
        handleNotificationIntent(intent)
        handleSharedImage(intent)
    }

    // The launcher can animate the *exit* snapshot over Flutter's first frame.
    // Suppress only that snapshot, leaving normal task switching unchanged.
    private fun suppressExitSnapshot(suppress: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!suppress)
        } else {
            val secure = WindowManager.LayoutParams.FLAG_SECURE
            if (suppress && (window.attributes.flags and secure) == 0) {
                window.addFlags(secure)
                addedSecureFlag = true
            } else if (!suppress && addedSecureFlag) {
                window.clearFlags(secure)
                addedSecureFlag = false
            }
        }
    }

    private fun exitToBackground(openRecording: Boolean): Boolean {
        if (openRecording) suppressExitSnapshot(true)
        try {
            val moved = moveTaskToBack(false)
            exitedByBack = moved && openRecording
            if (moved) hasEntryTarget = false
            return moved
        } finally {
            if (openRecording && !exitedByBack) suppressExitSnapshot(false)
        }
    }

    override fun onResume() {
        if (consumePickerReturn() || awaitingPageSample) {
            hasEntryTarget = true
            awaitingPageSample = false
        }
        // Consume even on a targeted return. Flutter can draw while inactive,
        // before the window gets focus, so send this before super.onResume().
        if (exitedByBack) {
            exitedByBack = false
            suppressExitSnapshot(false)
            if (!hasEntryTarget) taskChannel?.invokeMethod("onBackExitReturn", null)
        }
        super.onResume()
        clearReadNotificationBadges()
    }

    private fun clearReadNotificationBadges() {
        try {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val protectedFlags = Notification.FLAG_ONGOING_EVENT or
                Notification.FLAG_FOREGROUND_SERVICE or Notification.FLAG_NO_CLEAR
            for (active in manager.activeNotifications) {
                val notification = active.notification
                // 每份银行账单都有独立的待核对入口，普通启动不代表用户已经处理。
                if (active.tag?.startsWith(AutoBookingNotifications.TAG_PREFIX) == true ||
                    active.tag == "page_rules" || active.tag == StatementReminders.CHANNEL ||
                    (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        notification.channelId == StatementReminders.CHANNEL)) continue
                // Android 的角标来自已投递通知。保留持续任务和不显示角标的渠道，
                // 只移除已读通知，不调用会取消未来提醒的 Flutter cancel/cancelAll。
                val showsBadge = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    manager.getNotificationChannel(notification.channelId)?.canShowBadge() != false
                } else {
                    true
                }
                if (showsBadge && (notification.flags and protectedFlags) == 0) {
                    manager.cancel(active.tag, active.id)
                }
            }
        } catch (e: Exception) {
            LoggerPlugin.warning("MainActivity", "清除通知角标失败: ${e.message}")
        }
    }

    private fun handleSharedImage(intent: Intent?) {
        if (intent?.action == Intent.ACTION_SEND && intent.type?.startsWith("image/") == true) {
            android.util.Log.d("MainActivity", "✅ 收到图片分享")
            LoggerPlugin.info("MainActivity", "收到图片分享")

            val imageUri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            if (imageUri != null) {
                android.util.Log.d("MainActivity", "图片URI: $imageUri")
                LoggerPlugin.info("MainActivity", "分享图片URI: $imageUri")

                try {
                    // 复制图片到临时文件
                    val imagePath = copySharedImageToTemp(imageUri)
                    if (imagePath != null) {
                        android.util.Log.d("MainActivity", "图片已保存到: $imagePath")
                        LoggerPlugin.info("MainActivity", "分享图片已保存: $imagePath")

                        // 通知Flutter端（延迟一下确保Flutter已初始化）
                        android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                            notifyFlutterSharedImage(imagePath)
                        }, 500)
                    }
                } catch (e: Exception) {
                    android.util.Log.e("MainActivity", "处理分享图片失败: $e")
                    LoggerPlugin.error("MainActivity", "处理分享图片失败: ${e.message}")
                }
            }
        }
    }

    private fun copySharedImageToTemp(uri: Uri): String? {
        return try {
            val inputStream = contentResolver.openInputStream(uri) ?: return null

            // 创建临时文件
            val tempDir = File(cacheDir, "shared_images")
            tempDir.mkdirs()

            val timestamp = System.currentTimeMillis()
            val tempFile = File(tempDir, "shared_$timestamp.jpg")

            // 复制图片数据
            tempFile.outputStream().use { output ->
                inputStream.copyTo(output)
            }
            inputStream.close()

            tempFile.absolutePath
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "复制图片失败: $e")
            LoggerPlugin.error("MainActivity", "复制分享图片失败: ${e.message}")
            null
        }
    }

    private fun notifyFlutterSharedImage(imagePath: String) {
        try {
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger, SHARE_CHANNEL).invokeMethod("onImageShared", imagePath)
                android.util.Log.d("MainActivity", "✅ 已通知Flutter端: $imagePath")
                LoggerPlugin.info("MainActivity", "已通知Flutter端收到分享图片")
            }
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "通知Flutter失败: $e")
            LoggerPlugin.error("MainActivity", "通知Flutter失败: ${e.message}")
        }
    }

    private fun handleNotificationIntent(intent: Intent?) {
        if (intent?.action == StatementReminders.ACTION_TAP) {
            StatementReminders.receiveTap(applicationContext, intent) {
                runOnUiThread { statementChannel?.invokeMethod("tapAvailable", null) }
            }
            return
        }
        // 检查是否是从通知点击启动的
        val fromNotification = intent?.getBooleanExtra("from_notification", false) ?: false
        val fromNotificationClick = intent?.getBooleanExtra("from_notification_click", false) ?: false
        val notificationId = intent?.getIntExtra("notification_id", -1) ?: -1
        val timestamp = intent?.getLongExtra("timestamp", 0L) ?: 0L
        val clickTimestamp = intent?.getLongExtra("click_timestamp", 0L) ?: 0L

        if (fromNotification || fromNotificationClick) {
            android.util.Log.d("MainActivity", "✅ 应用从通知点击启动!")
            android.util.Log.d("MainActivity", "通知ID: $notificationId")
            android.util.Log.d("MainActivity", "时间戳: $timestamp")
            android.util.Log.d("MainActivity", "点击时间戳: $clickTimestamp")
            android.util.Log.d("MainActivity", "启动方式: ${if (fromNotificationClick) "BroadcastReceiver" else "Direct"}")
            android.util.Log.d("MainActivity", "Intent: $intent")

            // 这里可以添加其他处理逻辑，比如跳转到特定页面
        } else {
            android.util.Log.d("MainActivity", "应用正常启动（非通知点击）")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        taskChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.beecount.task").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "hasEntryTarget") {
                    result.success(hasEntryTarget)
                } else if (call.method == "background") {
                    // Only the root of our own task may send it to the background.
                    result.success(exitToBackground(call.arguments == true))
                } else {
                    result.notImplemented()
                }
            }
        }
        bindPageProbe(flutterEngine)
        AutoBookingNotifications.attach(applicationContext, flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.beecount.system_palette")
            .setMethodCallHandler { call, result ->
                if (call.method == "accent") {
                    result.success(systemPaletteAccent(this))
                } else {
                    result.notImplemented()
                }
            }

        statementChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.beecount.statement_reminders").apply {
            val context = applicationContext
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "refresh" -> StatementReminders.refresh(context, call.arguments, result::success)
                    "popTap" -> StatementReminders.popTap(context, result::success)
                    "clear" -> StatementReminders.clear(context) { result.success(null) }
                    else -> result.notImplemented()
                }
            }
        }

        // 日志桥接的MethodChannel
        val loggerChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOGGER_CHANNEL)
        LoggerPlugin.setup(loggerChannel)

        // AI 任务队列短时前台服务保活桥接
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AI_TASK_BG_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startOrUpdate" -> {
                    val title = call.argument<String>("title") ?: "BeeCount"
                    val body = call.argument<String>("body") ?: ""
                    AiTaskForegroundService.startOrUpdate(applicationContext, title, body)
                    result.success(null)
                }
                "stop" -> {
                    AiTaskForegroundService.stop(applicationContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.beecount.device_time_zone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "identifier" -> result.success(java.util.TimeZone.getDefault().id)
                    else -> result.notImplemented()
                }
            }

        // 截图监听的MethodChannel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREENSHOT_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startScreenshotObserver" -> {
                    startScreenshotObserver(flutterEngine)
                    result.success(true)
                }
                "stopScreenshotObserver" -> {
                    stopScreenshotObserver()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // 通知相关的MethodChannel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleNotification" -> {
                    val title = call.argument<String>("title") ?: "记账提醒"
                    val body = call.argument<String>("body") ?: "别忘了记录今天的收支哦 💰"
                    val scheduledTimeMillis = call.argument<Long>("scheduledTimeMillis") ?: 0
                    val notificationId = call.argument<Int>("notificationId") ?: 1001
                    
                    scheduleNotification(title, body, scheduledTimeMillis, notificationId)
                    result.success(true)
                }
                "cancelNotification" -> {
                    val notificationId = call.argument<Int>("notificationId") ?: 1001
                    cancelNotification(notificationId)
                    result.success(true)
                }
                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
                }
                "openAppSettings" -> {
                    openAppSettings()
                    result.success(true)
                }
                "getBatteryOptimizationInfo" -> {
                    result.success(getBatteryOptimizationInfo())
                }
                "openNotificationChannelSettings" -> {
                    openNotificationChannelSettings()
                    result.success(true)
                }
                "getNotificationChannelInfo" -> {
                    result.success(getNotificationChannelInfo())
                }
                "testDirectNotification" -> {
                    val title = call.argument<String>("title") ?: "直接测试通知"
                    val body = call.argument<String>("body") ?: "这是直接调用NotificationReceiver的测试"
                    val notificationId = call.argument<Int>("notificationId") ?: 7777

                    testDirectNotification(title, body, notificationId)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun scheduleNotification(title: String, body: String, scheduledTimeMillis: Long, notificationId: Int) {
        try {
            android.util.Log.d("MainActivity", "开始调度通知: ID=$notificationId, 时间=$scheduledTimeMillis")
            android.util.Log.d("MainActivity", "标题: $title")
            android.util.Log.d("MainActivity", "内容: $body")

            val intent = Intent(this, NotificationReceiver::class.java).apply {
                putExtra("title", title)
                putExtra("body", body)
                putExtra("notificationId", notificationId)
                // 使用动态包名构建action
                action = "${packageName}.NOTIFICATION_ALARM"
            }

            val pendingIntent = PendingIntent.getBroadcast(
                this,
                notificationId,
                intent,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                } else {
                    PendingIntent.FLAG_UPDATE_CURRENT
                }
            )

            val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager

            // 检查是否有精确闹钟权限
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (!alarmManager.canScheduleExactAlarms()) {
                    android.util.Log.w("MainActivity", "⚠️ 没有精确闹钟权限，尝试请求权限")
                    try {
                        val intent = Intent(android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                        startActivity(intent)
                    } catch (e: Exception) {
                        android.util.Log.e("MainActivity", "无法打开精确闹钟权限设置: $e")
                    }
                    return
                }
            }

            // 计算时间差用于调试
            val currentTime = System.currentTimeMillis()
            val timeDiff = scheduledTimeMillis - currentTime
            android.util.Log.d("MainActivity", "当前时间: $currentTime")
            android.util.Log.d("MainActivity", "调度时间: $scheduledTimeMillis")
            android.util.Log.d("MainActivity", "时间差: ${timeDiff / 1000}秒")

            if (timeDiff <= 0) {
                android.util.Log.w("MainActivity", "⚠️ 调度时间已过期，立即发送通知")
                // 如果时间已过，立即发送通知
                val receiver = NotificationReceiver()
                receiver.onReceive(this, intent)
                return
            }

            // 使用setExactAndAllowWhileIdle确保在休眠模式下也能触发
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                android.util.Log.d("MainActivity", "使用 setExactAndAllowWhileIdle 调度通知")
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, scheduledTimeMillis, pendingIntent)
            } else {
                android.util.Log.d("MainActivity", "使用 setExact 调度通知")
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, scheduledTimeMillis, pendingIntent)
            }

            android.util.Log.d("MainActivity", "✅ AlarmManager 通知调度成功")
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "❌ AlarmManager 通知调度失败: $e")
        }
    }

    private fun cancelNotification(notificationId: Int) {
        android.util.Log.d("MainActivity", "取消通知: ID=$notificationId")
        val intent = Intent(this, NotificationReceiver::class.java).apply {
            action = "${packageName}.NOTIFICATION_ALARM"
        }
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            notificationId,
            intent,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
        )

        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(pendingIntent)
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            powerManager.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }
    }

    private fun requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!powerManager.isIgnoringBatteryOptimizations(packageName)) {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                    data = Uri.parse("package:$packageName")
                }
                try {
                    startActivity(intent)
                } catch (e: Exception) {
                    // 如果无法打开请求页面，则打开应用设置
                    openAppSettings()
                }
            }
        }
    }

    private fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:$packageName")
        }
        startActivity(intent)
    }

    private fun getBatteryOptimizationInfo(): Map<String, Any> {
        val isIgnoring = isIgnoringBatteryOptimizations()
        val canRequest = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
        val manufacturer = Build.MANUFACTURER

        return mapOf(
            "isIgnoring" to isIgnoring,
            "canRequest" to canRequest,
            "manufacturer" to manufacturer,
            "model" to Build.MODEL,
            "androidVersion" to Build.VERSION.RELEASE
        )
    }

    private fun openNotificationChannelSettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val intent = Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    putExtra(Settings.EXTRA_CHANNEL_ID, "accounting_reminder")
                }
                startActivity(intent)
                android.util.Log.d("MainActivity", "打开通知渠道设置页面")
            } else {
                // Android 8.0以下版本打开应用通知设置
                openAppSettings()
            }
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "打开通知渠道设置失败: $e")
            // fallback到应用设置
            openAppSettings()
        }
    }

    private fun getNotificationChannelInfo(): Map<String, Any> {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val channel = notificationManager.getNotificationChannel("accounting_reminder")

                if (channel != null) {
                    val importanceLevel = when (channel.importance) {
                        NotificationManager.IMPORTANCE_NONE -> "none"
                        NotificationManager.IMPORTANCE_MIN -> "min"
                        NotificationManager.IMPORTANCE_LOW -> "low"
                        NotificationManager.IMPORTANCE_DEFAULT -> "default"
                        NotificationManager.IMPORTANCE_HIGH -> "high"
                        NotificationManager.IMPORTANCE_MAX -> "max"
                        else -> "unknown"
                    }

                    return mapOf(
                        "isEnabled" to (channel.importance != NotificationManager.IMPORTANCE_NONE),
                        "importance" to importanceLevel,
                        "sound" to (channel.sound != null),
                        "vibration" to channel.shouldVibrate(),
                        "bypassDnd" to channel.canBypassDnd(),
                        "showBadge" to channel.canShowBadge(),
                        "lightColor" to channel.lightColor,
                        "lockscreenVisibility" to channel.lockscreenVisibility
                    )
                } else {
                    android.util.Log.w("MainActivity", "通知渠道 'accounting_reminder' 不存在")
                    return mapOf(
                        "isEnabled" to false,
                        "importance" to "none",
                        "sound" to false,
                        "vibration" to false,
                        "channelExists" to false
                    )
                }
            } else {
                // Android 8.0以下版本的通知设置
                val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val notificationsEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    notificationManager.areNotificationsEnabled()
                } else {
                    true // 假设旧版本通知是开启的
                }

                return mapOf(
                    "isEnabled" to notificationsEnabled,
                    "importance" to "default",
                    "sound" to true,
                    "vibration" to true,
                    "legacyVersion" to true
                )
            }
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "获取通知渠道信息失败: $e")
            return mapOf(
                "isEnabled" to false,
                "importance" to "unknown",
                "sound" to false,
                "vibration" to false,
                "error" to (e.message ?: "Unknown error")
            )
        }
    }

    private fun testDirectNotification(title: String, body: String, notificationId: Int) {
        android.util.Log.d("MainActivity", "🔨 开始直接测试NotificationReceiver")
        android.util.Log.d("MainActivity", "标题: $title")
        android.util.Log.d("MainActivity", "内容: $body")
        android.util.Log.d("MainActivity", "ID: $notificationId")

        try {
            val receiver = NotificationReceiver()
            val intent = Intent().apply {
                putExtra("title", title)
                putExtra("body", body)
                putExtra("notificationId", notificationId)
            }

            receiver.onReceive(this, intent)
            android.util.Log.d("MainActivity", "✅ NotificationReceiver调用完成")
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "❌ 直接测试NotificationReceiver失败: $e")
        }
    }

    private fun startScreenshotObserver(flutterEngine: FlutterEngine) {
        try {
            android.util.Log.d("MainActivity", "========== 开始启动截图监听服务 ==========")
            LoggerPlugin.info("MainActivity", "开始启动截图监听服务")

            // 先停止旧的监听(如果有)
            stopScreenshotObserver()

            // 使用 ContentObserver 监听媒体库变化
            android.util.Log.d("MainActivity", "启动 ContentObserver 模式")
            LoggerPlugin.info("MainActivity", "截图监听模式: ContentObserver (监听媒体库变化)")
            startContentObserverMonitor(flutterEngine)

            android.util.Log.d("MainActivity", "========== 截图监听服务启动完成 ==========")
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "❌ 启动截图监听失败", e)
            LoggerPlugin.error("MainActivity", "启动截图监听失败: ${e.message}")
        }
    }

    /**
     * 启动 ContentObserver 截图监听
     * 监听媒体库变化，检测新增的截图文件
     */
    private fun startContentObserverMonitor(flutterEngine: FlutterEngine) {
        android.util.Log.d("MainActivity", "📸 配置 ContentObserver 模式...")
        LoggerPlugin.info("MainActivity", "开始配置 ContentObserver 截图监听")

        // 创建ContentObserver
        screenshotObserver = ScreenshotObserver(this) { screenshotPath ->
            android.util.Log.d("MainActivity", "✅ ContentObserver 检测到截图: $screenshotPath")
            LoggerPlugin.info("MainActivity", "ContentObserver 检测到截图，路径: ${screenshotPath.substringAfterLast('/')}")

            // 通知 Flutter 端
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREENSHOT_CHANNEL)
                .invokeMethod("onScreenshotDetected", screenshotPath)
        }

        // 注册ContentObserver
        val uri = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
            android.provider.MediaStore.Images.Media.getContentUri(android.provider.MediaStore.VOLUME_EXTERNAL)
        } else {
            android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        }

        android.util.Log.d("MainActivity", "   监听URI: $uri")
        contentResolver.registerContentObserver(uri, true, screenshotObserver!!)
        android.util.Log.d("MainActivity", "✅ ContentObserver 已注册到 MediaStore")
        LoggerPlugin.info("MainActivity", "ContentObserver 已注册到 MediaStore")
    }

    private fun stopScreenshotObserver() {
        try {
            // 停止ContentObserver
            screenshotObserver?.let {
                contentResolver.unregisterContentObserver(it)
                screenshotObserver = null
                android.util.Log.d("MainActivity", "✅ ContentObserver已注销")
            }

            android.util.Log.d("MainActivity", "✅ 截图监听已停止")
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "❌ 停止截图监听失败", e)
        }
    }

    override fun onDestroy() {
        taskChannel?.setMethodCallHandler(null)
        taskChannel = null
        statementChannel?.setMethodCallHandler(null)
        statementChannel = null
        super.onDestroy()
        stopScreenshotObserver()
    }
}
