package com.tntlikely.beecount.probe

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast
import androidx.core.content.ContextCompat
import com.tntlikely.beecount.R
import java.util.concurrent.Executors

/** A bounded reader shared by the manual probe and the opted-in rules variant. */
open class PageProbeService : AccessibilityService() {
    companion object {
        internal var connected: PageProbeService? = null
            private set

        internal val targets = mapOf("com.tencent.mm" to "wechat", "com.eg.android.AlipayGphone" to "alipay")
        private const val MAX_NODES = 500
        private const val MAX_CHARS = 4096
        private const val SAMPLE_MS = 3000L
    }

    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val reports by lazy { ProbeReports(this) }
    private val screenOff = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_OFF) cancel()
        }
    }
    private var registered = false

    internal open val rulesConsented get() = false
    internal open fun manualProbeChanged(running: Boolean) = Unit
    internal open fun handleRuleTile() = false
    private class Request(
        val trigger: String, val due: Long, val expires: Long,
        val analyze: ((String, List<ProbeNode>) -> Map<String, Any>)? = null,
        val complete: ((Map<String, Any>) -> Unit)? = null
    )
    @Volatile private var pending: Request? = null
    internal val remainingMs: Long
        get() = pending?.let { (it.due - SystemClock.elapsedRealtime()).coerceAtLeast(1) } ?: 0

    override fun onServiceConnected() {
        super.onServiceConnected()
        // Avoid retaining even a previously visited window in the accessibility client cache.
        if (Build.VERSION.SDK_INT >= 33) setCacheEnabled(false)
        if (!registered) {
            ContextCompat.registerReceiver(this, screenOff, IntentFilter(Intent.ACTION_SCREEN_OFF),
                ContextCompat.RECEIVER_NOT_EXPORTED)
            registered = true
        }
        connected = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) = Unit
    override fun onInterrupt() = cancel()

    private fun detach() {
        cancel()
        if (connected === this) connected = null
        if (registered) {
            unregisterReceiver(screenOff)
            registered = false
        }
    }

    override fun onUnbind(intent: Intent): Boolean {
        detach()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        detach()
        worker.shutdownNow()
        super.onDestroy()
    }

    protected fun locked() = getSystemService(KeyguardManager::class.java).isKeyguardLocked ||
        !getSystemService(PowerManager::class.java).isInteractive

    internal open fun cancel() {
        if (pending?.let { it.analyze == null } == true) manualProbeChanged(false)
        pending = null
        handler.removeCallbacksAndMessages(null)
    }

    internal fun start(seconds: Int? = null): Boolean {
        if (connected !== this || !reports.consented || locked() || pending != null) return false
        if (seconds != null && seconds !in 5..60) return false
        val now = SystemClock.elapsedRealtime()
        val delay = seconds?.times(1000L) ?: 850L
        val request = Request(if (seconds == null) "tile" else "timer", now + delay,
            if (seconds == null) now + 10000L else now + delay + 2000L)
        pending = request
        manualProbeChanged(true)
        schedule(request, delay)
        return true
    }

    internal fun sampleOnce(
        delay: Long, fromTile: Boolean,
        analyze: (String, List<ProbeNode>) -> Map<String, Any>,
        complete: (Map<String, Any>) -> Unit
    ): Boolean {
        if (connected !== this || !rulesConsented || locked() || pending != null) return false
        val due = SystemClock.elapsedRealtime() + delay
        val request = Request(if (fromTile) "tile" else "rule", due,
            due + if (fromTile) 9000L else 2000L, analyze, complete)
        pending = request
        schedule(request, delay)
        return true
    }

    private fun schedule(request: Request, delay: Long) {
        handler.postDelayed({
            if (pending !== request) return@postDelayed
            worker.execute {
                if (pending !== request) return@execute
                val result = try {
                    inspect(request)
                } catch (_: Exception) {
                    // Neither accessibility exceptions nor their messages belong in the log/report.
                    mapOf("status" to "error")
                }
                handler.post {
                    if (pending !== request) return@post
                    if (result == null) {
                        schedule(request, 350L)
                        return@post
                    }
                    pending = null
                    if (request.complete != null) {
                        if (rulesConsented && !locked()) request.complete.invoke(result)
                        return@post
                    }
                    manualProbeChanged(false)
                    if (!reports.consented) return@post
                    val saved = runCatching {
                        reports.add(mapOf(
                            "trigger" to request.trigger, "capturedAt" to System.currentTimeMillis(),
                            "sdk" to Build.VERSION.SDK_INT, "app" to "unknown", "truncated" to false
                        ) + result)
                    }.isSuccess
                    Toast.makeText(this, if (saved && result["status"] == "ok") R.string.probe_done
                        else R.string.probe_failed, Toast.LENGTH_SHORT).show()
                }
            }
        }, delay)
    }

    // Null means the quick-settings shade is still on top. Only check the root identity
    // while waiting. Never look through the shade or enumerate background windows.
    private fun inspect(request: Request): Map<String, Any>? {
        val now = SystemClock.elapsedRealtime()
        if (now >= request.expires) return mapOf("status" to "timeout")
        if (locked()) return mapOf("status" to "locked")
        val root = activeRoot()
        if (root == null) return if (request.trigger == "tile") null else mapOf("status" to "unsupported")
        try {
            val pkg = root.packageName?.toString()
            val app = targets[pkg] ?: return when {
                request.trigger == "tile" && (pkg == null || pkg == "android" ||
                    pkg == "com.android.systemui" || pkg == "com.miui.systemui" ||
                    pkg == "com.huawei.android.systemui") -> null
                else -> mapOf("status" to "unsupported")
            }
            if (pending !== request || locked()) return mapOf("status" to "locked")
            val sample = Sample(request, pkg!!, root.windowId, now + SAMPLE_MS)
            sample.read(root, -1, 0)
            if (pending !== request || locked()) return mapOf("status" to "locked")
            // Reject mixed samples if a transition has happened during a slow WebView traversal.
            val end = activeRoot()
            try {
                if (end == null || end.packageName?.toString() != pkg || end.windowId != root.windowId) {
                    return mapOf("status" to "unsupported", "app" to app)
                }
            } finally {
                end?.release()
            }
            if (request.analyze != null) {
                if (sample.truncated) return mapOf("status" to "truncated")
                if (sample.nodes.any { it.sensitive }) return mapOf("status" to "blocked")
                return request.analyze.invoke(app, sample.nodes)
            }
            val diagnostics = ProbeAnalyzer.analyze(sample.nodes)
            val version = runCatching {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(pkg, 0).versionName?.takeIf {
                    it.matches(Regex("[0-9.]{1,32}"))
                }
            }.getOrNull().orEmpty()
            return diagnostics + mapOf(
                "app" to app, "version" to version, "truncated" to sample.truncated,
                "status" to if (diagnostics["page"] == "blocked") "blocked" else "ok"
            )
        } finally {
            root.release()
        }
    }

    private fun activeRoot() =
        if (Build.VERSION.SDK_INT >= 33) getRootInActiveWindow(0) else rootInActiveWindow

    @Suppress("DEPRECATION")
    private fun AccessibilityNodeInfo.release() {
        if (Build.VERSION.SDK_INT < 33) recycle()
    }

    private inner class Sample(
        val request: Request, val pkg: String, val window: Int, val deadline: Long
    ) {
        val nodes = ArrayList<ProbeNode>()
        var truncated = false
        private var blocked = false
        private var visited = 0

        private fun stop(): Boolean {
            if (blocked || request !== pending) return true
            if (visited >= MAX_NODES || SystemClock.elapsedRealtime() >= deadline) {
                truncated = true
                return true
            }
            return false
        }

        fun read(n: AccessibilityNodeInfo, parent: Int, depth: Int) {
            if (stop()) return
            if (depth > 45) { truncated = true; return }
            val nodePackage = n.packageName?.toString()
            if (n.windowId != window || (nodePackage != null && nodePackage != pkg)) return
            if (n.isPassword || (Build.VERSION.SDK_INT >= 34 && n.isAccessibilityDataSensitive)) {
                blocked = true
                nodes.clear()
                nodes.add(ProbeNode(sensitive = true))
                return
            }
            val type = n.className?.toString()
            val canRead = n.isVisibleToUser && !n.isEditable && type?.endsWith("EditText") != true
            val index = nodes.size
            nodes.add(ProbeNode(
                parent = parent,
                text = if (canRead) limit(n.text) else null,
                description = if (canRead) limit(n.contentDescription) else null,
                className = type, hasId = !n.viewIdResourceName.isNullOrBlank(),
                resourceId = if (request.analyze != null) n.viewIdResourceName else null
            ))
            for (i in 0 until n.childCount) {
                if (stop()) break
                visited++
                val child = if (Build.VERSION.SDK_INT >= 33) n.getChild(i, 0) else n.getChild(i)
                if (child != null) {
                    try { read(child, index, depth + 1) } finally { child.release() }
                }
            }
        }

        private fun limit(value: CharSequence?): String? {
            if (value == null) return null
            if (value.length > MAX_CHARS) truncated = true
            return value.take(MAX_CHARS).toString()
        }
    }
}
