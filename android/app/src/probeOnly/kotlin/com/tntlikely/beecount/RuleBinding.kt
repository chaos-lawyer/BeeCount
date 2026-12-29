package com.tntlikely.beecount

import com.tntlikely.beecount.probe.PageProbeService
import io.flutter.embedding.engine.FlutterEngine

internal fun MainActivity.bindRules(@Suppress("UNUSED_PARAMETER") engine: FlutterEngine) =
    PageProbeService::class.java
