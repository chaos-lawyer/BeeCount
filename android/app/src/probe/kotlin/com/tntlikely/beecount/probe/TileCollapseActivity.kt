package com.tntlikely.beecount.probe

import android.app.Activity
import android.os.Build
import android.os.Bundle

/**
 * Windowless trampoline used only as a fallback when [PageProbeTile] needs to
 * collapse the notification shade on Android 12+ without an active
 * AccessibilityService global action.
 */
class TileCollapseActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        finish()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            overrideActivityTransition(OVERRIDE_TRANSITION_OPEN, 0, 0)
            overrideActivityTransition(OVERRIDE_TRANSITION_CLOSE, 0, 0)
        } else {
            @Suppress("DEPRECATION")
            overridePendingTransition(0, 0)
        }
    }
}
