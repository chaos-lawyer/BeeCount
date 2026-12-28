package com.tntlikely.beecount

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.CoroutineWorker
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequest
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import kotlin.coroutines.resume
import kotlin.coroutines.suspendCoroutine
import java.io.IOException
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import okhttp3.Call
import okhttp3.Callback
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import org.json.JSONArray
import org.json.JSONObject

class StatementReminderWorker(context: Context, params: WorkerParameters) :
    CoroutineWorker(context, params) {
    override suspend fun doWork(): Result = suspendCoroutine { done ->
        // Periodic work gets another opportunity even if the server is temporarily unavailable.
        StatementReminders.poll(applicationContext) { done.resume(Result.success()) }
    }
}

internal object StatementReminders {
    const val CHANNEL = "statement_reconciliation"
    const val ACTION_TAP = "com.beecount.statement_reminders.TAP"
    private const val NONCE = "statement_nonce"
    private const val ALERTS = "alerts"
    private const val PENDING = "pending"
    private const val INTERVAL = 30L
    private const val MAX_BYTES = 512L * 1024

    // Activity and WorkManager share a process. Serialize state transitions only;
    // logout, taps and server changes must not wait behind a slow HTTP response.
    private val state = Executors.newSingleThreadExecutor()
    private val client by lazy {
        OkHttpClient.Builder()
            .followRedirects(false).followSslRedirects(false)
            .connectTimeout(8, TimeUnit.SECONDS).readTimeout(10, TimeUnit.SECONDS)
            .callTimeout(15, TimeUnit.SECONDS).build()
    }
    private var active: Call? = null

    private fun prefs(context: Context) = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)

    private fun session(context: Context, source: StatementSource) =
        source.session(context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter." + source.sessionKey, null))

    private fun schedule(context: Context) {
        val work = PeriodicWorkRequest.Builder(StatementReminderWorker::class.java,
            INTERVAL, TimeUnit.MINUTES)
            .setInitialDelay(INTERVAL, TimeUnit.MINUTES)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .build()
        WorkManager.getInstance(context)
            .enqueueUniquePeriodicWork(CHANNEL, ExistingPeriodicWorkPolicy.KEEP, work)
    }

    private fun reset(context: Context) {
        active?.cancel()
        active = null
        prefs(context).edit().clear().commit()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.activeNotifications.filter { it.tag == CHANNEL }.forEach { manager.cancel(CHANNEL, it.id) }
    }

    fun clear(context: Context, done: () -> Unit) {
        state.execute {
            runCatching { reset(context) }
            runCatching { WorkManager.getInstance(context).cancelUniqueWork(CHANNEL) }
            done()
        }
    }

    fun refresh(context: Context, args: Any?, done: (List<String>?) -> Unit) {
        poll(context, args as? Map<*, *> ?: emptyMap<String, String>(), done)
    }

    fun poll(context: Context, args: Map<*, *>? = null, done: (List<String>?) -> Unit) {
        state.execute {
            val source = runCatching {
                val saved = prefs(context)
                val previous = StatementSource.from(saved.all)
                if (args == null) return@runCatching previous
                val current = StatementSource.from(args) ?: return@runCatching null
                if (session(context, current) == null) return@runCatching null
                if (!current.sameAccount(previous)) reset(context)
                val edit = saved.edit()
                current.fields.forEach { (key, value) -> edit.putString(key, value) }
                edit.apply()
                runCatching { schedule(context) }
                current
            }.getOrNull()
            if (source == null || !runCatching { fetch(context, source, done) }.getOrDefault(false)) {
                done(null)
            }
        }
    }

    private fun fetch(context: Context, source: StatementSource, done: (List<String>?) -> Unit): Boolean {
        val token = StatementSource.token(session(context, source)) ?: return false
        val request = Request.Builder().url(source.inbox)
            .header("Authorization", "Bearer $token").build()
        active?.cancel()
        val call = client.newCall(request)
        active = call
        call.enqueue(object : Callback {
            override fun onFailure(call: Call, e: IOException) = complete(null)

            override fun onResponse(call: Call, response: Response) {
                val ids = runCatching {
                    response.use {
                        val body = it.body ?: return@use null
                        if (it.code != 200 || body.source().request(MAX_BYTES + 1)) return@use null
                        StatementSource.parseIds(body.string())
                    }
                }.getOrNull()
                complete(ids)
            }

            private fun complete(ids: List<String>?) {
                state.execute {
                    // Ignore old responses even if a new login has the same server and user.
                    if (active !== call) return@execute done(null)
                    active = null
                    val current = runCatching { StatementSource.token(session(context, source)) }.getOrNull()
                    if (ids == null || current != token) return@execute done(null)
                    runCatching { publish(context, source, ids) }
                    done(ids)
                }
            }
        })
        return true
    }

    private fun alerts(saved: SharedPreferences): StatementAlerts {
        val obj = JSONObject(saved.getString(ALERTS, "{}") ?: "{}")
        val values = obj.keys().asSequence().associateWith { obj.getString(it) }.toMutableMap()
        return StatementAlerts(values)
    }

    @SuppressLint("MissingPermission") // Runtime, app and channel permissions checked before posting.
    private fun publish(context: Context, source: StatementSource, ids: List<String>) {
        val saved = prefs(context)
        val alerts = alerts(saved)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val fields = source.fields
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL,
                fields.getValue("channelName"), NotificationManager.IMPORTANCE_DEFAULT))
        }
        alerts.reconcile(
            ids,
            cancel = { manager.cancel(CHANNEL, it) },
            available = {
                // Leave headroom for other channels and avoid platform burst throttling.
                minOf(8, 20 - manager.activeNotifications.count { it.tag == CHANNEL })
            },
            notify = { nonce ->
                if (!canNotify(context, manager)) return@reconcile false
                val id = nonce.hashCode()
                val intent = Intent(context, MainActivity::class.java).setAction(ACTION_TAP)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    .putExtra(NONCE, nonce)
                val click = PendingIntent.getActivity(context, id, intent,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_CANCEL_CURRENT)
                val notification = NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle(fields.getValue("title"))
                    .setContentText(fields.getValue("body"))
                    .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                    .setContentIntent(click).setAutoCancel(true).build()
                runCatching { manager.notify(CHANNEL, id, notification) }.isSuccess
            },
        )
        saved.edit().putString(ALERTS, JSONObject(alerts.entries).toString()).commit()
    }

    private fun canNotify(context: Context, manager: NotificationManager): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED) return false
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = manager.getNotificationChannel(CHANNEL) ?: return false
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun receiveTap(context: Context, intent: Intent, available: () -> Unit) {
        // MainActivity is exported. Never accept statement IDs, accounts or URLs from an Intent.
        val nonce = intent.getStringExtra(NONCE) ?: return
        intent.removeExtra(NONCE)
        state.execute {
            val accepted = runCatching {
                val saved = prefs(context)
                val source = StatementSource.from(saved.all) ?: return@runCatching false
                if (session(context, source) == null) return@runCatching false
                val alerts = alerts(saved)
                val id = alerts.consume(nonce) ?: return@runCatching false
                val pending = JSONArray(saved.getString(PENDING, "[]") ?: "[]").put(id)
                saved.edit().putString(ALERTS, JSONObject(alerts.entries).toString())
                    .putString(PENDING, pending.toString()).commit()
            }.getOrDefault(false)
            if (accepted) available()
        }
    }

    fun popTap(context: Context, done: (Map<String, String>?) -> Unit) {
        state.execute {
            val tap = runCatching {
                val saved = prefs(context)
                val source = StatementSource.from(saved.all) ?: return@runCatching null
                if (session(context, source) == null) return@runCatching null
                val pending = JSONArray(saved.getString(PENDING, "[]") ?: "[]")
                val id = pending.remove(0) as? String ?: return@runCatching null
                saved.edit().putString(PENDING, pending.toString()).commit()
                source.tap(id)
            }.getOrNull()
            done(tap)
        }
    }
}
