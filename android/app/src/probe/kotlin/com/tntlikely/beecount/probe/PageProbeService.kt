package com.tntlikely.beecount.probe

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Rect
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import androidx.core.content.ContextCompat
import java.util.concurrent.Executors

/** Bounded active-window reader for the sole registered service, PageRulesService. */
abstract class PageProbeService : AccessibilityService() {
    companion object {
        internal var connected: PageProbeService? = null
            private set

        internal val targets = mapOf("com.tencent.mm" to "wechat", "com.eg.android.AlipayGphone" to "alipay")
        private val reverseTargets = targets.entries.associate { (k, v) -> v to k }
        private const val MAX_NODES = 1200
        private const val MAX_CHARS = 4096
        private const val SAMPLE_MS = 3000L

        internal fun appIdForPackage(pkg: String): String = targets[pkg] ?: pkg
        internal fun packageForAppId(app: String): String = reverseTargets[app] ?: app
        internal fun isSystemShade(pkg: String?): Boolean {
            if (pkg.isNullOrBlank() || pkg == "android") return true
            val lower = pkg.lowercase()
            return lower.contains("systemui") || lower == "com.android.launcher" ||
                lower.endsWith(".launcher") || lower.endsWith(".launcher3")
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val screenOff = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_OFF) cancel()
        }
    }
    private var registered = false

    internal abstract val rulesConsented: Boolean
    private class Request(
        val fromTile: Boolean,
        val expires: Long,
        val analyze: (String, List<ProbeNode>) -> Map<String, Any>,
        val complete: (Map<String, Any>) -> Unit,
    )
    @Volatile private var pending: Request? = null
    protected val sampling: Boolean get() = pending != null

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
        pending = null
        handler.removeCallbacksAndMessages(null)
    }

    internal fun dismissNotificationShade(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            performGlobalAction(GLOBAL_ACTION_DISMISS_NOTIFICATION_SHADE)

    internal fun sampleOnce(
        delay: Long, fromTile: Boolean,
        analyze: (String, List<ProbeNode>) -> Map<String, Any>,
        complete: (Map<String, Any>) -> Unit
    ): Boolean {
        if (connected !== this || !rulesConsented || locked() || pending != null) return false
        val due = SystemClock.elapsedRealtime() + delay
        val request = Request(fromTile, due + if (fromTile) 9000L else 2000L, analyze, complete)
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
                    // Never expose accessibility exceptions or their messages.
                    mapOf("status" to "error")
                }
                handler.post {
                    if (pending !== request) return@post
                    if (result == null) {
                        schedule(request, 350L)
                        return@post
                    }
                    pending = null
                    if (rulesConsented && !locked()) request.complete(result)
                }
            }
        }, delay)
    }

    // Null means the quick-settings shade or our own app is still on top.
    // Wait until the target payment app is visible or the capture window expires.
    private fun inspect(request: Request): Map<String, Any>? {
        val now = SystemClock.elapsedRealtime()
        if (now >= request.expires) return mapOf("status" to "timeout")
        if (locked()) return mapOf("status" to "locked")
        val root = findTargetRoot()
        if (root == null) return if (request.fromTile) null else mapOf("status" to "unsupported")
        try {
            val pkg = root.packageName?.toString()
            if (pkg.isNullOrBlank() || isSystemShade(pkg) || pkg == packageName) {
                return if (request.fromTile) null else mapOf("status" to "unsupported")
            }
            val app = appIdForPackage(pkg)
            if (pending !== request || locked()) return mapOf("status" to "locked")
            val sample = Sample(request, pkg, root.windowId, now + SAMPLE_MS)
            sample.read(root, -1, 0)
            if (pending !== request || locked()) return mapOf("status" to "locked")
            // Reject mixed samples if a transition has happened during a slow WebView traversal.
            val end = findTargetRoot()
            try {
                if (end == null || end.packageName?.toString() != pkg || end.windowId != root.windowId) {
                    return if (request.fromTile) null else mapOf("status" to "unsupported", "app" to app)
                }
            } finally {
                end?.release()
            }
            return request.analyze(app, sample.nodes)
        } finally {
            root.release()
        }
    }

    protected fun findTargetRoot(): AccessibilityNodeInfo? {
        val active = activeRoot()
        if (active != null) {
            val pkg = active.packageName?.toString()
            if (!pkg.isNullOrBlank() && !isSystemShade(pkg) && pkg != packageName) {
                return active
            }
            active.release()
        }
        val appWindows = runCatching { windows }.getOrNull().orEmpty()
            .filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }
            .sortedByDescending { it.layer }
        for (win in appWindows) {
            val node = runCatching { win.root }.getOrNull() ?: continue
            val pkg = node.packageName?.toString()
            if (!pkg.isNullOrBlank() && !isSystemShade(pkg) && pkg != packageName) {
                return node
            }
            node.release()
        }
        return null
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
            if (depth > 60) return
            val nodePackage = n.packageName?.toString()
            if (n.windowId != window || (nodePackage != null && nodePackage != pkg)) return
            if (n.isPassword || (Build.VERSION.SDK_INT >= 34 && n.isAccessibilityDataSensitive)) {
                // Skip sensitive / password fields without aborting the entire screen.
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
                resourceId = n.viewIdResourceName,
                bounds = if (canRead && request.fromTile) {
                    val rect = Rect()
                    n.getBoundsInScreen(rect)
                    if (rect.isEmpty) null else FieldBounds(window, rect.left, rect.top, rect.right, rect.bottom)
                } else null,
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
