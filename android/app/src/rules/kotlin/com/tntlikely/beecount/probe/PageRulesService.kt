package com.tntlikely.beecount.probe

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.res.Configuration
import android.graphics.Rect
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
    private var waitingForOwner = false
    private var armed = false
    internal val tileActive get() = waitingForOwner || (armed && !waitingTile)
    private var sample: Receipt? = null
    private val picker by lazy { RulePicker(this) }
    private var captureOwner: String? = null
    private var pickedFields = emptyMap<String, String>()
    private var returningFromPicker = false
    private var sampleTime = 0L
    private var deadline = 0L
    private var scheduled = false
    private val expire = Runnable {
        if (armed || waitingForOwner) settings.issue("timeout")
        cancel()
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        // An old diagnostics-only installation may still have the Android service enabled.
        if (!rulesConsented) {
            disableSelf()
            return
        }
        refreshRules()
        RuleRunner.recover(applicationContext)
    }

    private var activeOwner: String? = null
    internal fun refreshRules(ownerOnly: Boolean = false) {
        if (ownerOnly && activeOwner == RuleRunner.owner) return
        val resumeTile = ownerOnly && waitingForOwner && !locked() && rulesConsented
        activeOwner = RuleRunner.owner
        cancel()
        recent.clear()
        active = if (settings.enabled) settings.rules().filter {
            it["enabled"] == true && it["owner"] == RuleRunner.owner
        } else emptyList()
        updateSubscription()
        if (resumeTile && capture(0)) {
            waitingTile = false
            if (!readSample(0, true)) toast(R.string.rule_miss)
        }
    }

    private fun updateSubscription() {
        val info = serviceInfo ?: return
        info.flags = info.flags or
            AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
            AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        // During manual capture, allow reading any foreground app.
        // Outside capture, subscribe only to packages with enabled rules.
        if (armed) {
            info.packageNames = null
            info.eventTypes = 0
        } else {
            val packages = active.map { packageForAppId(it["app"].toString()) }.distinct()
            info.packageNames = packages.toTypedArray()
            info.eventTypes = if (packages.isEmpty()) 0 else
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        }
        info.notificationTimeout = 160
        serviceInfo = info
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || active.isEmpty() || !settings.enabled || armed || sample != null ||
            scheduled || locked()) return
        val pkg = event.packageName?.toString() ?: return
        val app = appIdForPackage(pkg)
        if (active.none { it["app"] == app }) return
        // Coalesce layout bursts without indefinitely postponing a continuously updating receipt.
        scheduled = true
        main.postDelayed({
            scheduled = false
            if (armed || sample != null || !settings.enabled || locked()) return@postDelayed
            if (sampling) {
                main.postDelayed({ if (!sampling) observe(app) }, 400)
            } else observe(app)
        }, 390)
    }

    private fun observe(expected: String) {
        if (armed || sample != null || !settings.enabled || locked()) return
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
        val fingerprint = ruleDigest(*listOf("ruleId","orderHash","amountCents","merchant","note","channel","occurredAt","reason")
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
        val owner = RuleRunner.owner?.takeIf { it.isNotBlank() } ?: return false
        cancel()
        captureOwner = owner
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

    internal fun handleRuleTile(): Boolean {
        if (!rulesConsented) return false
        if (tileActive) {
            cancel()
            toast(R.string.rule_capture_cancel)
            return true
        }
        // The system can recreate only the accessibility service. Resolve
        // the local session on demand, even if no automatic rules are enabled.
        // Do not retain or read a wallet page before the owner is known.
        if (RuleRunner.owner == null) {
            cancel()
            waitingForOwner = true
            armExpiry(15000)
            toast(R.string.rule_capture_collapse)
            RuleRunner.recover(applicationContext, forPicker = true)
            return true
        }
        // A direct tile press starts a picker even before the first rule exists.
        if (!waitingTile && !capture(0)) {
            toast(R.string.rule_setup)
            return true
        }
        waitingTile = false
        toast(if (readSample(850, true)) R.string.rule_capture_collapse else R.string.rule_miss)
        return true
    }

    private fun parseSample(app: String, nodes: List<ProbeNode>): RuleData {
        var issue = "empty"
        val receipt = ReceiptParser.parse(
            nodes,
            app,
            allowInferredDetail = true,
            allowGeneric = true,
        ) { issue = it }
        return when {
            receipt == null -> mapOf("status" to issue)
            receipt.amountError.isNotEmpty() -> mapOf("status" to receipt.amountError)
            receipt.fields.none { it.field == "amount" } -> mapOf("status" to "amount")
            else -> mapOf("receipt" to receipt)
        }
    }

    private fun readSample(delay: Long, tile: Boolean): Boolean {
        armExpiry(delay + 15000)
        val started = sampleOnce(delay, tile, ::parseSample) { result ->
            if (!canCapture()) return@sampleOnce
            val receipt = result["receipt"] as? Receipt
            when {
                receipt == null -> reject(result["status"] as? String)
                tile -> showPicker(receipt)
                else -> accept(receipt, emptyMap())
            }
        }
        if (!started) clearCapture()
        return started
    }

    private fun canCapture(): Boolean {
        if (!armed) return false
        if (rulesConsented && captureOwner == RuleRunner.owner && !locked()) return true
        cancel()
        return false
    }

    private fun reject(status: String?) {
        clearCapture()
        // Only fixed error codes leave the temporary sample.
        settings.issue(when (status) {
            "blocked", "timeout", "unsupported", "truncated", "unknownPage", "changed",
            "amount", "ambiguous", "currency", "missingTime", "error", "picker" -> status
            else -> "empty"
        })
        toast(R.string.rule_miss)
    }

    private fun accept(receipt: Receipt, picked: Map<String, String>) {
        val owner = captureOwner
        clearCapture()
        captureOwner = owner
        sample = receipt
        sampleTime = System.currentTimeMillis()
        pickedFields = picked.toMap()
        returningFromPicker = picked.isNotEmpty()
        armExpiry(300000)
        toast(if (returningFromPicker) R.string.rule_picked else R.string.rule_captured)
    }

    internal fun consumePickerReturn(): Boolean {
        checkExpiry()
        val pending = returningFromPicker
        returningFromPicker = false
        return pending
    }

    private fun showPicker(receipt: Receipt) {
        val window = receipt.fields.firstNotNullOfOrNull { it.bounds?.window }
        if (window == null || !sameWindow(receipt.app, window)) return reject("changed")
        val bounds = receipt.fields.mapNotNull { field ->
            field.bounds?.let { field.selector to Rect(it.left, it.top, it.right, it.bottom) }
        }.groupBy({ it.first }, { it.second })
        val monitor = object : Runnable {
            override fun run() {
                if (!picker.showing || !canCapture()) return
                if (!sameWindow(receipt.app, window)) return cancel()
                main.postDelayed(this, 450)
            }
        }
        armExpiry(120000)
        if (!picker.show(receipt, bounds, onDone = { picked ->
                // The overlay must never dispatch the touch to the wallet. After
                // dismissing it, check the foreground and typed values again.
                if (canCapture()) confirmPick(receipt, window, picked.toMap())
            }, onCancel = { cancel() })) {
            reject("picker")
            return
        }
        main.postDelayed(monitor, 450)
    }

    private fun confirmPick(receipt: Receipt, window: Int, picked: Map<String, String>) {
        if (!sameWindow(receipt.app, window) || !RuleMatcher.validPick(receipt, picked)) {
            return reject("changed")
        }
        armExpiry(10000)
        val started = sampleOnce(90, false, ::parseSample) { result ->
            if (!canCapture()) return@sampleOnce
            val check = result["receipt"] as? Receipt
            val unchanged = check != null && sameWindow(receipt.app, window) && if (receipt.page == "custom") {
                picked.all { (name, selector) ->
                    val before = receipt.fields.singleOrNull { it.field == name && it.selector == selector }
                    val after = check.fields.singleOrNull { it.field == name && it.selector == selector }
                    before != null && after != null && before.value == after.value
                }
            } else {
                RuleMatcher.captureReceipt(check, receipt.app, 0L) ==
                    RuleMatcher.captureReceipt(receipt, receipt.app, 0L)
            }
            if (!unchanged) {
                reject("changed")
            } else {
                // The verification pass has no screen bounds. Keep only typed
                // fields in memory until the user returns to the rule editor.
                accept(check!!, picked)
            }
        }
        if (!started) reject("changed")
    }

    private fun sameWindow(app: String, window: Int): Boolean = runCatching {
        if (locked()) return false
        val root = findTargetRoot() ?: return false
        try {
            val pkg = root.packageName?.toString() ?: return false
            root.windowId == window && appIdForPackage(pkg) == app
        } finally {
            @Suppress("DEPRECATION")
            if (android.os.Build.VERSION.SDK_INT < 33) root.recycle()
        }
    }.getOrDefault(false)

    private fun appLabel(app: String): String = runCatching {
        val pkg = packageForAppId(app)
        val info = packageManager.getApplicationInfo(pkg, 0)
        packageManager.getApplicationLabel(info).toString().take(40)
    }.getOrDefault(app)

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (picker.showing) cancel()
    }

    internal fun state(out: JSONObject) {
        checkExpiry()
        out.put("capturing", armed)
        sample?.let { receipt ->
            val data = RuleMatcher.captureReceipt(receipt, receipt.app, sampleTime) ?: return
            val json = JSONObject(data)
            json.put("appName", appLabel(receipt.app))
            if (pickedFields.isNotEmpty()) json.put("pickedFields", JSONObject(pickedFields))
            out.put("sample", json)
        }
    }

    internal fun preview(rule: RuleData): String {
        checkExpiry()
        val receipt = sample ?: return "{}"
        val trial = rule + mapOf("enabled" to true, "id" to "preview")
        val data = RuleMatcher.matchReceipt(receipt, receipt.app, listOf(trial), sampleTime) ?: return "{}"
        return JSONObject(data).toString()
    }

    private fun checkExpiry() {
        if (deadline == 0L) return
        if (locked() || !rulesConsented || captureOwner != RuleRunner.owner) {
            cancel()
        } else if (SystemClock.elapsedRealtime() >= deadline) expire.run()
    }

    private fun armExpiry(duration: Long) {
        main.removeCallbacks(expire)
        deadline = SystemClock.elapsedRealtime() + duration
        main.postDelayed(expire, duration)
    }

    private fun clearCapture() {
        main.removeCallbacks(expire)
        waitingForOwner = false
        if (armed) {
            armed = false
            updateSubscription()
        }
        waitingTile = false
        sample = null
        picker.dismiss()
        pickedFields = emptyMap()
        returningFromPicker = false
        captureOwner = null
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
            (foreground != null && appIdForPackage(foreground) == app) || (editing && foreground == packageName)
        }
        finally {
            @Suppress("DEPRECATION")
            if (android.os.Build.VERSION.SDK_INT < 33) root.recycle()
        }
    }

    private fun toast(message: Int) =
        Toast.makeText(this, appLocalized().getString(message), Toast.LENGTH_SHORT).show()
}
