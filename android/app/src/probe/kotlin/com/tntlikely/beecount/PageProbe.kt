package com.tntlikely.beecount

import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Build
import android.util.AtomicFile
import com.tntlikely.beecount.probe.PageProbeTile
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread

private val cleanupStarted = AtomicBoolean()

/** Remove only the retired diagnostics store, independently of rule consent and account data. */
internal fun removeLegacyProbeData(context: Context) {
    if (!cleanupStarted.compareAndSet(false, true)) return
    thread(name = "page-rule-cleanup", isDaemon = true) {
        runCatching { context.deleteSharedPreferences("page-probe-consent") }
        runCatching { AtomicFile(File(context.noBackupFilesDir, "page-probe-v1.json")).delete() }
    }
}

internal fun MainActivity.requestRuleTile(): Boolean {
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
