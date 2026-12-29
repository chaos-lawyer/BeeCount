package com.tntlikely.beecount.probe

import android.annotation.TargetApi
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.Toast
import com.tntlikely.beecount.R

@TargetApi(24)
class PageProbeTile : TileService() {
    private val handler = Handler(Looper.getMainLooper())

    override fun onStartListening() {
        super.onStartListening()
        update()
    }

    override fun onStopListening() {
        handler.removeCallbacksAndMessages(null)
        super.onStopListening()
    }

    private fun update() {
        handler.removeCallbacksAndMessages(null)
        val tile = qsTile ?: return
        val active = (PageProbeService.connected?.remainingMs ?: 0) > 0
        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = packageManager.getServiceInfo(android.content.ComponentName(this, javaClass), 0)
            .loadLabel(packageManager)
        if (Build.VERSION.SDK_INT >= 29) {
            tile.subtitle = if (active) getString(R.string.probe_active) else null
        }
        tile.updateTile()
        if (active) handler.postDelayed({ update() }, 1000)
    }

    override fun onClick() {
        super.onClick()
        val service = PageProbeService.connected
        val message = when {
            isLocked -> R.string.probe_locked
            service == null -> R.string.probe_setup
            service.handleRuleTile() -> { update(); return }
            service.remainingMs > 0 -> {
                service.cancel()
                R.string.probe_cancel
            }
            service.start() -> R.string.probe_collapse
            else -> R.string.probe_setup
        }
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
        update()
    }
}
