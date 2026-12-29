package com.tntlikely.beecount.probe

import android.content.Context
import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileNotFoundException

/** All access is serialized on the main thread. No Flutter preference / sync keys. */
internal class ProbeReports(context: Context) {
    private val file = AtomicFile(File(context.noBackupFilesDir, "page-probe-v1.json"))
    private val prefs = context.getSharedPreferences("page-probe-consent", Context.MODE_PRIVATE)

    var consented: Boolean
        get() = prefs.getBoolean("accepted", false)
        set(value) { prefs.edit().putBoolean("accepted", value).apply() }

    fun clear() = file.delete()

    // Restricted to the field structure produced by ProbeAnalyzer and the capture envelope.
    fun list(): List<Map<String, Any>> {
        val data = try {
            JSONArray(file.readFully().toString(Charsets.UTF_8))
        } catch (_: FileNotFoundException) {
            return emptyList()
        }
        return (0 until data.length()).map { decode(data.getJSONObject(it)) }
    }

    private fun decode(obj: JSONObject): Map<String, Any> = obj.keys().asSequence().associateWith { key ->
        when (val value = obj.get(key)) {
            is JSONObject -> decode(value)
            is JSONArray -> (0 until value.length()).map { decode(value.getJSONObject(it)) }
            else -> value
        }
    }

    fun add(report: Map<String, Any>) = save(listOf(report) + list().take(19))

    fun label(time: Long, page: String) {
        require(page in setOf("success", "detail", "other", "unknown"))
        save(list().map {
            if ((it["capturedAt"] as Number).toLong() == time) it + ("actualPage" to page) else it
        })
    }

    private fun save(rows: List<Map<String, Any>>) {
        val bytes = JSONArray(rows).toString().toByteArray()
        val stream = file.startWrite()
        try {
            stream.write(bytes)
            file.finishWrite(stream)
        } catch (e: Exception) {
            file.failWrite(stream)
            throw e
        }
    }
}
