package com.tntlikely.beecount

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.provider.Settings
import com.tntlikely.beecount.probe.PageProbeService
import com.tntlikely.beecount.probe.PageProbeTile
import com.tntlikely.beecount.probe.ProbeReports
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

internal fun MainActivity.bindPageProbe(engine: FlutterEngine) {
    val reports = ProbeReports(this)
    val component = ComponentName(this, bindRules(engine))
    MethodChannel(engine.dartExecutor.binaryMessenger, "com.tntlikely.beecount/page_probe")
        .setMethodCallHandler { call, result ->
            val service = PageProbeService.connected
            try {
                when (call.method) {
                    "status" -> {
                        val enabled = service != null || runCatching {
                            Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
                                .orEmpty().split(':').any { ComponentName.unflattenFromString(it) == component }
                        }.getOrDefault(false)
                        result.success(mapOf(
                            "sdk" to Build.VERSION.SDK_INT,
                            "enabled" to enabled,
                            "connected" to (service != null),
                            "consented" to reports.consented,
                            "remainingMs" to (service?.remainingMs ?: 0L),
                            "reports" to if (reports.consented) reports.list() else emptyList()
                        ))
                    }
                    "grantConsent" -> {
                        reports.consented = true
                        result.success(null)
                    }
                    "openSettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }
                    "revokeConsent" -> {
                        service?.cancel()
                        reports.consented = false
                        reports.clear()
                        if (service?.rulesConsented == false) service.disableSelf()
                        result.success(null)
                    }
                    "addTile" -> result.success(reports.consented && requestProbeTile())
                    "arm" -> {
                        val seconds = call.argument<Int>("seconds") ?: 0
                        result.success(service?.start(seconds) == true)
                    }
                    "cancel" -> {
                        service?.cancel()
                        result.success(null)
                    }
                    "label" -> {
                        if (reports.consented) reports.label(
                            requireNotNull(call.argument<Number>("capturedAt")).toLong(),
                            requireNotNull(call.argument<String>("actualPage")))
                        result.success(null)
                    }
                    "clear" -> {
                        service?.cancel()
                        reports.clear()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("probe_unavailable", null, null)
            }
        }
}

internal fun MainActivity.requestProbeTile(): Boolean {
    if (Build.VERSION.SDK_INT < 33) return false
    return runCatching {
        getSystemService(StatusBarManager::class.java).requestAddTileService(
            ComponentName(this, PageProbeTile::class.java),
            packageManager.getServiceInfo(ComponentName(this, PageProbeTile::class.java), 0)
                .loadLabel(packageManager), Icon.createWithResource(this, R.drawable.ic_page_probe),
            mainExecutor
        ) { /* The system owns the prompt. Manual editing is always available. */ }
        true
    }.getOrDefault(false)
}
