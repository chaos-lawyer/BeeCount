package com.tntlikely.beecount.probe

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.widget.Toast
import com.tntlikely.beecount.R
import org.json.JSONObject

/** Subscription is empty until consent, the master switch, and a matching rule are all present. */
class PageRulesService : PageProbeService() {
    private val settings by lazy { RuleSettings(this) }
    internal override val rulesConsented get() = settings.consented
    private val main = Handler(Looper.getMainLooper())
    private val recent = linkedMapOf<String, Long>()
    private var active = emptyList<RuleData>()
    private var waitingTile = false
    private var armed = false
    private var probing = false
    private var sample: Receipt? = null
    private var sampleApp = ""
    private var sampleTime = 0L
    private var deadline = 0L
    private var scheduled = false
    private val expire = Runnable {
        if (armed) settings.issue("timeout")
        clearCapture()
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        refreshRules()
        RuleRunner.recover(applicationContext)
    }

    private var activeOwner: String? = null
    internal fun refreshRules(ownerOnly: Boolean = false) {
        if (ownerOnly && activeOwner == RuleRunner.owner) return
        activeOwner = RuleRunner.owner
        cancel()
        recent.clear()
        active = if (settings.enabled) settings.rules().filter {
            it["enabled"] == true && it["owner"] == RuleRunner.owner
        } else emptyList()
        updateSubscription()
    }

    internal override fun manualProbeChanged(running: Boolean) {
        probing = running
        updateSubscription()
    }

    private fun updateSubscription() {
        val info = serviceInfo ?: return
        // Android can also apply the event package filter to getRootInActiveWindow.
        // Pause automatic delivery and allow either wallet during a manual sample.
        val manual = armed || probing
        val packages = if (manual) targets.keys else
            targets.filterValues { app -> active.any { it["app"] == app } }.keys
        info.packageNames = packages.toTypedArray()
        info.eventTypes = if (manual || packages.isEmpty()) 0 else
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        info.notificationTimeout = 160
        serviceInfo = info
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || active.isEmpty() || !settings.enabled || armed || probing || sample != null ||
            scheduled || locked()) return
        val app = targets[event.packageName?.toString()] ?: return
        if (active.none { it["app"] == app }) return
        // Coalesce layout bursts without indefinitely postponing a continuously updating receipt.
        scheduled = true
        main.postDelayed({
            scheduled = false
            if (armed || probing || sample != null || !settings.enabled || locked()) return@postDelayed
            if (remainingMs > 0) {
                main.postDelayed({ if (remainingMs == 0L) observe(app) }, 400)
            } else observe(app)
        }, 390)
    }

    private fun observe(expected: String) {
        if (armed || probing || sample != null || !settings.enabled || locked()) return
        val rules = active
        val inspect: (String, List<ProbeNode>) -> RuleData = { app, nodes ->
            if (expected != app) emptyMap() else RuleMatcher.match(nodes, app, rules,
                System.currentTimeMillis()).orEmpty()
        }
        sampleOnce(0L, false, inspect) { first ->
            if (rules !== active || !settings.enabled) return@sampleOnce
            RulePopup.checkMatch(first)
            if (!first.containsKey("ruleId")) return@sampleOnce
            // A loading transition can briefly show the last receipt, or the original
            // amount before a discount appears. Require two stable observations.
            sampleOnce(280L, false, inspect) { second ->
                if (rules === active && settings.enabled && first - "capturedAt" == second - "capturedAt") {
                    handle(second)
                }
            }
        }
    }

    private fun handle(match: RuleData) {
        val rule = active.singleOrNull { it["id"] == match["ruleId"] } ?: return
        val reason = match["reason"] as? String ?: ""
        val now = SystemClock.elapsedRealtime()
        val fingerprint = ruleDigest(*listOf("ruleId","orderHash","amountCents","merchant","channel","occurredAt","reason")
            .map { match[it].toString() }.toTypedArray())
        recent.entries.removeAll { now - it.value > 8000 }
        if (recent.put(fingerprint, now) != null) return
        if (reason in setOf("changed", "conflict", "ambiguous", "currency", "amount")) {
            settings.issue(reason)
        }
        if ((match["amountCents"] as? Number)?.toLong()?.let { it > 0 } != true) return
        val mode = rule["mode"]?.toString()?.takeUnless { it == "inherit" } ?: settings.mode
        RuleRunner.submit(applicationContext, match + mapOf("rule" to rule, "op" to "bill", "mode" to mode))
    }

    internal fun capture(seconds: Int): Boolean {
        if (!rulesConsented || locked() || seconds !in listOf(0, 5, 10, 20, 30)) return false
        cancel()
        armed = true
        updateSubscription()
        settings.issue("")
        if (seconds == 0) {
            waitingTile = true
            armExpiry(120000)
            return true
        }
        return readSample(seconds * 1000L, false)
    }

    internal override fun handleRuleTile(): Boolean {
        if (!rulesConsented) return false
        if (waitingTile) {
            waitingTile = false
            toast(if (readSample(850, true)) R.string.probe_collapse else R.string.rule_miss)
            return true
        }
        if (armed) {
            cancel()
            toast(R.string.probe_cancel)
            return true
        }
        if (ProbeReports(this).consented) return false
        // A direct tile press without an editor is a manual run of enabled rules.
        if (active.isEmpty() || !settings.enabled || sample != null) {
            toast(R.string.rule_setup)
            return true
        }
        val rules = active
        if (remainingMs > 0) super.cancel()
        val started = sampleOnce(850, true, { app, nodes ->
            RuleMatcher.match(nodes, app, rules, System.currentTimeMillis()).orEmpty()
        }) {
            if (rules === active && settings.enabled && it.containsKey("ruleId")) handle(it)
            else toast(R.string.rule_miss)
        }
        toast(if (started) R.string.probe_collapse else R.string.rule_miss)
        return true
    }

    private fun readSample(delay: Long, tile: Boolean): Boolean {
        armExpiry(delay + 15000)
        val started = sampleOnce(delay, tile, { app, nodes ->
            val receipt = ReceiptParser.parse(nodes, app)
            if (receipt == null || RuleMatcher.captureReceipt(receipt, app, System.currentTimeMillis()) == null)
                mapOf("status" to if (ProbeAnalyzer.analyze(nodes)["page"] == "blocked") "blocked" else "empty")
            else mapOf("receipt" to receipt, "app" to app)
        }) { result ->
            if (!armed) return@sampleOnce
            clearCapture()
            val receipt = result["receipt"] as? Receipt
            if (receipt == null) {
                settings.issue(when (result["status"]) {
                    "blocked" -> "blocked"
                    "timeout" -> "timeout"
                    else -> "empty"
                })
                toast(R.string.rule_miss)
            } else {
                sample = receipt
                sampleTime = System.currentTimeMillis()
                sampleApp = result.getValue("app").toString()
                armExpiry(300000)
                toast(R.string.rule_captured)
            }
        }
        if (!started) clearCapture()
        return started
    }

    internal fun state(out: JSONObject) {
        checkExpiry()
        out.put("capturing", armed)
        sample?.let { receipt ->
            RuleMatcher.captureReceipt(receipt, sampleApp, sampleTime)?.let { out.put("sample", JSONObject(it)) }
        }
    }

    internal fun preview(rule: RuleData): String {
        checkExpiry()
        val receipt = sample ?: return "{}"
        val trial = rule + mapOf("enabled" to true, "id" to "preview")
        val data = RuleMatcher.matchReceipt(receipt, sampleApp, listOf(trial), sampleTime) ?: return "{}"
        return JSONObject(data).toString()
    }

    private fun checkExpiry() {
        if (deadline > 0 && SystemClock.elapsedRealtime() >= deadline) expire.run()
    }

    private fun armExpiry(duration: Long) {
        main.removeCallbacks(expire)
        deadline = SystemClock.elapsedRealtime() + duration
        main.postDelayed(expire, duration)
    }

    private fun clearCapture() {
        main.removeCallbacks(expire)
        if (armed) {
            armed = false
            updateSubscription()
        }
        waitingTile = false
        sample = null
        sampleApp = ""
        sampleTime = 0L
        deadline = 0L
    }

    internal override fun cancel() {
        super.cancel()
        main.removeCallbacksAndMessages(null)
        scheduled = false
        clearCapture()
        RulePopup.dismiss()
    }

    internal fun screenLocked() = locked()

    internal fun showingReceipt(app: String, editing: Boolean = false): Boolean {
        if (locked() || !settings.enabled) return false
        val root = if (android.os.Build.VERSION.SDK_INT >= 33) getRootInActiveWindow(0) else rootInActiveWindow
        if (root == null) return false
        return try {
            val foreground = root.packageName?.toString()
            targets[foreground] == app || (editing && foreground == packageName)
        }
        finally {
            @Suppress("DEPRECATION")
            if (android.os.Build.VERSION.SDK_INT < 33) root.recycle()
        }
    }

    private fun toast(message: Int) = Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
}
