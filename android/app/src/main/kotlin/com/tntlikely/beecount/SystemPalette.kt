package com.tntlikely.beecount

import android.content.Context
import android.content.res.Resources
import android.os.Build

/** Android 12+ exposes the current wallpaper palette without wallpaper access. */
internal fun systemPaletteAccent(context: Context): Int? {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
    return try {
        context.getColor(android.R.color.system_accent1_500)
    } catch (_: Resources.NotFoundException) {
        null
    }
}
