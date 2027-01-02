package com.tntlikely.beecount.probe

import android.Manifest
import android.annotation.SuppressLint
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.os.Build
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.tntlikely.beecount.MainActivity
import com.tntlikely.beecount.R
import org.json.JSONObject
import java.math.BigDecimal

internal object RuleAlerts {
    const val OPEN = "com.tntlikely.beecount.rule.OPEN"
    private const val CHANNEL = "page_rules"

    fun allowed(c: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
            != PackageManager.PERMISSION_GRANTED) return false
        return NotificationManagerCompat.from(c).areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < 26 || c.getSystemService(NotificationManager::class.java)
                .getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }

    fun protected(c: Context) = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        .getBoolean("flutter.app_lock_enabled", false)

    fun open(c: Context, id: String) = Intent(c, MainActivity::class.java).apply {
        action = OPEN
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        putExtra(OPEN, id)
    }

    fun clear(c: Context) {
        val manager = c.getSystemService(NotificationManager::class.java)
        manager.activeNotifications.filter { it.tag == CHANNEL }.forEach { manager.cancel(CHANNEL, it.id) }
        RulePopup.dismiss()
    }

    fun cancel(c: Context, id: String) {
        c.getSystemService(NotificationManager::class.java).cancel(CHANNEL, id.hashCode())
        RulePopup.dismiss(id)
    }

    fun amount(item: JSONObject): String =
        "¥" + BigDecimal.valueOf(item.optLong("amountCents"), 2).toPlainString()

    fun summary(item: JSONObject): String =
        listOf("merchant", "category", "account").map { item.optString(it).trim() }
            .filter { it.isNotBlank() }.joinToString(" · ").take(130)

    @SuppressLint("MissingPermission")
    fun present(c: Context, request: JSONObject, item: JSONObject) {
        val status = item.getString("status")
        val op = request.getString("op")
        if (status == "duplicate") return
        val id = item.optString("taskId").ifBlank { request.optString("taskId") }
        val prefs = RuleSettings(c)
        if (!prefs.consented || (op == "bill" && !prefs.enabled)) return
        if (op != "bill" && id.isNotBlank()) cancel(c, id)
        val ui = c.appLocalized()
        if (status == "undone" || status == "ignored" || (op == "confirm" && status == "booked")) {
            if (status != "ignored") Toast.makeText(c, ui.getString(if (status == "undone") R.string.rule_undone
                else R.string.rule_saved), Toast.LENGTH_SHORT).show()
            return
        }
        if (status != "pending" && status != "booked") {
            if (op != "bill") Toast.makeText(c, ui.getString(R.string.rule_failed), Toast.LENGTH_SHORT).show()
            val reason = item.optString("reason", "error")
            if (reason != "history") prefs.issue(reason)
            return
        }
        val mode = request.optString("mode", "notify")
        val booked = status == "booked"
        val quick = item.optBoolean("canConfirm")
        if (mode == "silent" || (booked && !prefs.notifySuccess)) return
        val restricted = protected(c)
        if (mode == "popup" && !booked && !restricted && RulePopup.show(request, item)) return
        if (!allowed(c)) { prefs.issue("notifications"); return }
        val manager = c.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, ui.getString(R.string.rule_channels),
                NotificationManager.IMPORTANCE_DEFAULT).apply { setShowBadge(false) })
        }
        val pi = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val view = PendingIntent.getActivity(c, id.hashCode(), open(c, id), pi)
        val caption = ui.getString(when {
            booked -> R.string.rule_success
            quick -> R.string.rule_pending
            else -> R.string.rule_review
        })
        val summary = if (restricted) ui.getString(R.string.rule_private) else summary(item)
        val n = NotificationCompat.Builder(c, CHANNEL)
            .setContentTitle(if (restricted) caption else caption + "  " + amount(item))
            .setContentText(summary).setStyle(NotificationCompat.BigTextStyle().bigText(summary))
            .setSmallIcon(R.drawable.ic_page_probe).setContentIntent(view)
            .setAutoCancel(true).setOnlyAlertOnce(true)
            .setVisibility(if (prefs.hideOnLock || restricted) NotificationCompat.VISIBILITY_SECRET
                else NotificationCompat.VISIBILITY_PUBLIC)
        fun action(label: Int, command: String) {
            val intent = Intent(c, RuleActions::class.java).setAction(command).putExtra("taskId", id)
            n.addAction(0, ui.getString(label), PendingIntent.getBroadcast(c, id.hashCode(), intent, pi))
        }
        if (!restricted && !booked && quick) action(R.string.rule_confirm, "confirm")
        n.addAction(0, ui.getString(if (booked) R.string.rule_view else R.string.rule_edit), view)
        if (!restricted) {
            if (!booked) action(R.string.rule_ignore, "ignore")
            else if (item.optBoolean("canUndo")) action(R.string.rule_undo, "undo")
        }
        manager.notify(CHANNEL, id.hashCode(), n.build())
    }
}

/** Only immutable PendingIntents from this application can reach this receiver. */
class RuleActions : BroadcastReceiver() {
    override fun onReceive(c: Context, intent: Intent) {
        val op = intent.action ?: return
        val id = intent.getStringExtra("taskId") ?: return
        if (!id.startsWith("page-") || op !in setOf("ignore", "confirm", "undo")) return
        if (c.getSystemService(KeyguardManager::class.java).isKeyguardLocked || RuleAlerts.protected(c)) {
            Toast.makeText(c, c.appLocalized().getString(R.string.rule_unlock), Toast.LENGTH_SHORT).show()
            return
        }
        val result = goAsync()
        RuleRunner.submit(c, mapOf("op" to op, "taskId" to id)) { result.finish() }
    }
}
