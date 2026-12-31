package com.tntlikely.beecount

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import com.tntlikely.beecount.probe.*
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

internal fun MainActivity.bindPageProbe(engine: FlutterEngine) {
    removeLegacyProbeData(applicationContext)
    val prefs = RuleSettings(applicationContext)
    RuleRunner.attach(applicationContext, engine)
    consumePickerReturn = {
        (PageProbeService.connected as? PageRulesService)?.consumePickerReturn() == true
    }
    MethodChannel(engine.dartExecutor.binaryMessenger, "com.tntlikely.beecount/page_rules")
        .setMethodCallHandler { call, result ->
            val service = PageProbeService.connected as? PageRulesService
            try {
                val value: Any = when (call.method) {
                    // The overview needs no rule definitions or temporary receipt sample.
                    "status" -> mapOf(
                        "enabled" to prefs.switchedOn,
                        "connected" to (service != null)
                    )
                    "state" -> prefs.state().apply {
                        put("notifications", RuleAlerts.allowed(this@bindPageProbe))
                        put("connected", service != null)
                        put("capturing", false)
                        if (prefs.consented) service?.state(this)
                    }.toString()
                    "save" -> {
                        prefs.save(JSONObject(call.arguments as String))
                        service?.refreshRules()
                        RuleRunner.onSettingsChanged(applicationContext)
                        true
                    }
                    "consent" -> { prefs.accept(); true }
                    "revoke" -> {
                        awaitingPageSample = false
                        prefs.revoke()
                        RuleRunner.clear(applicationContext)
                        RuleAlerts.clear(this)
                        service?.refreshRules()
                        service?.disableSelf()
                        true
                    }
                    "accessibility" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        true
                    }
                    "notifications" -> {
                        val primary = if (android.os.Build.VERSION.SDK_INT >= 26)
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        else null
                        val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        startActivity(primary?.takeIf { it.resolveActivity(packageManager) != null } ?: fallback)
                        true
                    }
                    "addTile" -> prefs.consented && requestRuleTile()
                    "capture" -> {
                        awaitingPageSample = service?.capture((call.arguments as Number).toInt()) == true
                        awaitingPageSample
                    }
                    "preview" -> service?.preview(JSONObject(call.arguments as String).asData()) ?: "{}"
                    "cancel" -> { awaitingPageSample = false; service?.cancel(); true }
                    "popOpen" -> {
                        val key = intent?.getStringExtra(RuleAlerts.OPEN)
                        intent?.removeExtra(RuleAlerts.OPEN)
                        if (prefs.consented && key != null && key.length <= 200) key else ""
                    }
                    "dismiss" -> { RuleAlerts.cancel(this, call.arguments as String); true }
                    else -> { result.notImplemented(); return@setMethodCallHandler }
                }
                result.success(value)
            } catch (_: Exception) {
                result.error("rule_unavailable", null, null)
            }
        }
}
