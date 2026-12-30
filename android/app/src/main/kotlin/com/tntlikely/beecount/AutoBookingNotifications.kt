package com.tntlikely.beecount

import android.Manifest
import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Receipt actions never go through the exported Activity or a public URL. */
internal object AutoBookingNotifications {
    private const val BRIDGE = "com.tntlikely.beecount/auto_booking"
    private const val CHANNEL = "ai_task_center"
    const val TAG_PREFIX = "auto_booking:"
    private const val RECEIPT_ID = 1
    private val main = Handler(Looper.getMainLooper())
    private var foreground: MethodChannel? = null
    private var background: MethodChannel? = null
    private var worker: FlutterEngine? = null
    private val waiting = mutableListOf<(MethodChannel) -> Unit>()
    private var active = 0
    private val stop = Runnable {
        if (active == 0) {
            worker?.destroy()
            worker = null
            background = null
        }
    }

    fun attach(context: Context, engine: FlutterEngine, isWorker: Boolean = false) {
        val bridge = MethodChannel(engine.dartExecutor.binaryMessenger, BRIDGE)
        fun detach() {
            if (foreground === bridge) foreground = null
            if (background === bridge) background = null
        }
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() = detach()
            override fun onEngineWillDestroy() {
                detach()
                bridge.setMethodCallHandler(null)
            }
        })
        bridge.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> {
                    if (isWorker) background = bridge else foreground = bridge
                    result.success(true)
                    val queue = waiting.toList()
                    waiting.clear()
                    queue.forEach { it(bridge) }
                }
                "show" -> result.success(runCatching {
                    show(context, call.arguments as Map<*, *>)
                }.getOrDefault(false))
                else -> result.notImplemented()
            }
        }
    }

    private fun appLock(c: Context) = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        .getBoolean("flutter.app_lock_enabled", false)

    @SuppressLint("MissingPermission")
    private fun show(c: Context, args: Map<*, *>): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        if (!NotificationManagerCompat.from(c).areNotificationsEnabled()) return false
        fun text(key: String) = args[key] as String
        val manager = c.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, text("channelName"), NotificationManager.IMPORTANCE_HIGH)
                    .apply { description = text("channelDescription") }
            )
            if (manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE) return false
        }
        val task = text("taskId")
        val draft = text("draftId")
        val locked = appLock(c)
        val hide = locked || c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getBoolean("flutter.hideAmounts", false)
        val view = Intent(Intent.ACTION_VIEW,
            Uri.parse("beecount://open?page=ai_tasks").buildUpon().appendQueryParameter("taskId", task).build(),
            c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val body = if (hide) text("privateBody") else text("body")
        val notification = NotificationCompat.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_auto_booking)
            .setContentTitle(if (hide) text("privateTitle") else text("title"))
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(PendingIntent.getActivity(c, 0, view, flags))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
        if (!locked && text("token").isNotEmpty()) {
            // PendingIntent identity includes the unique draft. Two lines of
            // the same task must not replace each other's action extras.
            val command = Intent(c, AutoBookingUndoReceiver::class.java)
                .setAction(TAG_PREFIX + draft)
            for (key in listOf("taskId", "draftId", "token", "undoneMessage", "failedMessage", "unlockMessage")) {
                command.putExtra(key, text(key))
            }
            val action = PendingIntent.getBroadcast(c, 0, command, flags)
            notification.addAction(NotificationCompat.Action.Builder(0, text("undoLabel"), action)
                .setAuthenticationRequired(true).build())
        }
        manager.notify(TAG_PREFIX + draft, RECEIPT_ID, notification.build())
        return true
    }

    fun undo(c: Context, intent: Intent, finish: () -> Unit) {
        val draft = intent.getStringExtra("draftId")
        if (draft.isNullOrBlank() || intent.action != TAG_PREFIX + draft) {
            finish()
            return
        }
        val manager = c.getSystemService(NotificationManager::class.java)
        fun locked() = appLock(c) || c.getSystemService(KeyguardManager::class.java).isKeyguardLocked
        fun toast(key: String) {
            Toast.makeText(c, intent.getStringExtra(key), Toast.LENGTH_SHORT).show()
        }
        if (locked()) {
            toast("unlockMessage")
            finish()
            return
        }

        active++
        main.removeCallbacks(stop)
        var completed = false
        lateinit var send: (MethodChannel) -> Unit
        lateinit var timeout: Runnable
        fun complete(ok: Boolean) {
            if (completed) return
            completed = true
            waiting.remove(send)
            main.removeCallbacks(timeout)
            if (ok) manager.cancel(TAG_PREFIX + draft, RECEIPT_ID)
            toast(if (ok) "undoneMessage" else "failedMessage")
            finish()
            active--
            if (active == 0 && worker != null) main.postDelayed(stop, 5000)
        }
        send = { bridge ->
            if (locked()) complete(false)
            else bridge.invokeMethod("undo", mapOf(
                "taskId" to intent.getStringExtra("taskId"),
                "draftId" to draft,
                "token" to intent.getStringExtra("token"),
            ), object : MethodChannel.Result {
                override fun success(result: Any?) = complete(result == true)
                override fun error(code: String, message: String?, details: Any?) = complete(false)
                override fun notImplemented() = complete(false)
            })
        }
        timeout = Runnable { complete(false) }
        main.postDelayed(timeout, 8500)
        try {
            val ready = foreground ?: background
            if (ready != null) {
                send(ready)
            } else {
                waiting.add(send)
                if (worker == null) {
                    val engine = FlutterEngine(c)
                    worker = engine
                    attach(c, engine, isWorker = true)
                    val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
                    engine.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(bundle, "autoBookingBackground"))
                }
            }
        } catch (_: Exception) {
            complete(false)
        }
    }
}

class AutoBookingUndoReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        AutoBookingNotifications.undo(context.applicationContext, intent) { pending.finish() }
    }
}
