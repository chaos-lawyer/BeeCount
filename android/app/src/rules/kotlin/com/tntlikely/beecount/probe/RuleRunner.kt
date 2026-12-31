package com.tntlikely.beecount.probe

import android.content.Context
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.util.UUID

/** Serializes receipt and action delivery. Both Flutter entry points use the same
 * Dart ledger implementation. A new engine is only needed after Activity teardown. */
internal object RuleRunner {
    private val main = Handler(Looper.getMainLooper())
    private class Endpoint(val channel: MethodChannel, val background: Boolean) {
        var ready = false
        var interrupted: (() -> Unit)? = null
    }
    private var ui: Endpoint? = null
    private var worker: Endpoint? = null
    private var backgroundEngine: FlutterEngine? = null
    private var pending: String? = null
    private var sessionListener: SharedPreferences.OnSharedPreferenceChangeListener? = null
    private var generation = 0L
    private var lastOwner: String? = null
    var owner: String? = null
        private set
    private val callbacks = mutableMapOf<String, () -> Unit>()
    private val stopWorker = Runnable {
        if (pending == null) {
            val e = backgroundEngine
            backgroundEngine = null
            worker = null
            e?.destroy()
        }
    }

    private fun changeOwner(c: Context, value: Any?) {
        val next = (value as? String)?.takeIf { it.matches(Regex("[a-f0-9]{64}")) }.orEmpty()
        owner = next
        if (lastOwner != next) {
            if (lastOwner != null) {
                clear(c)
                RuleAlerts.clear(c)
            }
            lastOwner = next
        }
        (PageProbeService.connected as? PageRulesService)?.refreshRules(ownerOnly = true)
        recover(c)
    }

    // Only watch key names. Account identifiers, sessions and secrets stay on the Dart side.
    private fun watchSession(c: Context) {
        if (sessionListener != null) return
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key != null && !key.startsWith("flutter.beecount_cloud_session_") &&
                key != "flutter.cloud_active_type" && key != "flutter.cloud_queue_beecount_changes_while_local" &&
                !(key.startsWith("flutter.cloud_") && key.endsWith("_cfg"))) return@OnSharedPreferenceChangeListener
            owner = null
            val ticket = ++generation
            main.postDelayed({
                if (ticket != generation) return@postDelayed
                val endpoint = ui?.takeIf { it.ready } ?: worker?.takeIf { it.ready }
                if (endpoint == null) recover(c) else {
                    endpoint.channel.invokeMethod("owner", null, object : MethodChannel.Result {
                        override fun success(result: Any?) {
                            if (ticket == generation) changeOwner(c, result)
                        }
                        override fun error(code: String, message: String?, details: Any?) = success(null)
                        override fun notImplemented() = success(null)
                    })
                }
            }, 100)
        }
        sessionListener = listener
        c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .registerOnSharedPreferenceChangeListener(listener)
    }

    fun attach(context: Context, engine: FlutterEngine, background: Boolean = false) {
        watchSession(context.applicationContext)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "com.tntlikely.beecount/page_rules_runner")
        val endpoint = Endpoint(channel, background)
        if (background) worker = endpoint else ui = endpoint
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() { endpoint.ready = false }
            override fun onEngineWillDestroy() {
                val detached = ui === endpoint || worker === endpoint
                if (ui === endpoint) ui = null
                if (worker === endpoint) worker = null
                channel.setMethodCallHandler(null)
                endpoint.interrupted?.invoke()
                if (detached) main.post { recover(context) }
            }
        })
        channel.setMethodCallHandler { call, result ->
            if (call.method != "ready") result.notImplemented()
            else {
                endpoint.ready = true
                result.success(true)
                if (endpoint === ui || ui?.ready != true) changeOwner(context, call.arguments)
                else recover(context)
            }
        }
    }

    private fun inbox(c: Context) = c.getSharedPreferences("rule-delivery-v1", Context.MODE_PRIVATE)

    fun submit(c: Context, data: RuleData, finished: (() -> Unit)? = null) {
        val context = c.applicationContext
        if (!RuleSettings(context).consented) { finished?.invoke(); return }
        val key = UUID.randomUUID().toString()
        val entry = JSONObject(data).put("queuedAt", System.currentTimeMillis())
        inbox(context).edit().putString(key, entry.toString()).apply()
        if (finished != null) {
            callbacks[key] = finished
            main.postDelayed({ callbacks.remove(key)?.invoke() }, 7500)
        }
        recover(context)
    }

    fun clear(c: Context) {
        inbox(c).edit().clear().apply()
        callbacks.values.toList().forEach { it() }
        callbacks.clear()
    }

    fun onSettingsChanged(context: Context) {
        // Do not execute queued events under a newly selected account or processing mode.
        for ((key, value) in inbox(context).all) {
            if (key != pending && (value as? String)?.let { JSONObject(it).optString("op") } == "bill")
                inbox(context).edit().remove(key).apply()
        }
    }

    fun recover(c: Context, forPicker: Boolean = false) {
        if (pending != null) return
        val prefs = RuleSettings(c)
        if (!prefs.consented) return
        val store = inbox(c)
        val now = System.currentTimeMillis()
        val entries = store.all.mapNotNull { (k, value) ->
            val obj = runCatching { JSONObject(value as String) }.getOrNull()
            if (obj == null || now - obj.optLong("queuedAt") !in 0L..86400000L ||
                (obj.optString("op") == "bill" && !prefs.switchedOn)) {
                store.edit().remove(k).apply()
                callbacks.remove(k)?.invoke()
                null
            } else k to obj
        }
        main.removeCallbacks(stopWorker)
        val needOwner = owner == null &&
            (forPicker || (prefs.switchedOn && prefs.rules().any { it["enabled"] == true }))
        if (entries.isEmpty() && !needOwner) {
            if (backgroundEngine != null) main.postDelayed(stopWorker, 12000)
            return
        }
        val endpoint = ui?.takeIf { it.ready } ?: worker?.takeIf { it.ready }
        if (endpoint == null) {
            if (worker == null && ui == null) {
                try {
                    val engine = FlutterEngine(c)
                    backgroundEngine = engine
                    attach(c, engine, true)
                    val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
                    engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(bundle, "pageRulesBackground"))
                    main.postDelayed({
                        if (engine === backgroundEngine && worker?.ready == false) {
                            prefs.issue("error")
                            stopWorker.run()
                        }
                    }, 30000)
                } catch (_: Exception) {
                    prefs.issue("error")
                    stopWorker.run()
                }
            }
            return
        }
        if (owner == null || entries.isEmpty()) return
        val (key, entry) = entries.minBy { it.second.optLong("queuedAt") }
        pending = key
        // Retry a lost engine or unavailable local database once, using the
        // original capturedAt/order identity. A late first callback is ignored.
        var done = false
        lateinit var timeout: Runnable
        fun complete(value: String?) {
            if (done || pending != key) return
            done = true
            main.removeCallbacks(timeout)
            endpoint.interrupted = null
            pending = null
            val response = runCatching { JSONObject(value ?: "{}") }.getOrNull()
            val valid = store.contains(key) && prefs.consented
            val retryable = response == null || !response.has("status") ||
                (response.optString("status") == "error" && response.optString("reason") == "unavailable")
            if (valid && retryable && !entry.optBoolean("retried")) {
                store.edit().putString(key, entry.put("retried", true).toString()).apply()
                main.postDelayed({ recover(c) }, 650)
                return
            }
            if (valid) {
                store.edit().remove(key).apply()
                if (retryable) prefs.issue("error")
                else runCatching { RuleAlerts.present(c, entry, response) }.onFailure { prefs.issue("error") }
            }
            callbacks.remove(key)?.invoke()
            main.post { recover(c) }
        }
        endpoint.interrupted = { complete(null) }
        timeout = Runnable {
            complete(null)
            if (endpoint.background) stopWorker.run()
        }
        main.postDelayed(timeout, 30000)
        endpoint.channel.invokeMethod("perform", entry.toString(), object : MethodChannel.Result {
            override fun success(result: Any?) = complete(result as? String)
            override fun error(code: String, message: String?, details: Any?) = complete(null)
            override fun notImplemented() = complete(null)
        })
    }
}
