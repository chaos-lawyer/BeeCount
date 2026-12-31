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
        val active = (PageProbeService.connected as? PageRulesService)?.tileActive == true
        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.label = packageManager.getServiceInfo(android.content.ComponentName(this, javaClass), 0)
            .loadLabel(packageManager)
        if (Build.VERSION.SDK_INT >= 29) {
            tile.subtitle = if (active) getString(R.string.rule_capture_active) else null
        }
        tile.updateTile()
        if (active) handler.postDelayed({ update() }, 1000)
    }

    override fun onClick() {
        super.onClick()
        val service = PageProbeService.connected as? PageRulesService
        if (isLocked) {
            Toast.makeText(this, R.string.rule_capture_locked, Toast.LENGTH_SHORT).show()
        } else if (service?.handleRuleTile() != true) {
            Toast.makeText(this, R.string.rule_setup, Toast.LENGTH_SHORT).show()
        }
        update()
    }
}
