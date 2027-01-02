package com.tntlikely.beecount.probe

import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Build
import android.os.LocaleList
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

internal typealias RuleData = Map<String, Any>

/** Resolve a Context localized to the app's in-app language preference
 * (FlutterSharedPreferences `flutter.selected_language` / `_country`).
 * Falls back to the system locale when no override is configured. */
internal fun Context.appLocalized(): Context {
    val sp = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    val lang = sp.getString("flutter.selected_language", null)?.trim().orEmpty()
    if (lang.isEmpty()) return this
    val country = sp.getString("flutter.selected_language_country", null)?.trim().orEmpty()
    val locale = if (country.isNotEmpty()) Locale(lang, country) else Locale(lang)
    val config = Configuration(resources.configuration)
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
        val list = if (lang == "zh") LocaleList(locale) else LocaleList(locale, Locale.ENGLISH)
        config.setLocales(list)
    } else {
        @Suppress("DEPRECATION")
        config.setLocale(locale)
    }
    return createConfigurationContext(config)
}

internal fun JSONObject.asData(): RuleData = keys().asSequence().mapNotNull { key ->
    val value = get(key)
    if (value == JSONObject.NULL) null else key to when (value) {
        is JSONObject -> value.asData()
        is JSONArray -> (0 until value.length()).mapNotNull {
            value.optJSONObject(it)?.asData() ?: value.optString(it).takeIf { s -> s.isNotEmpty() }
        }
        else -> value
    }
}.toMap()

/** Only selectors, bindings and opt-in preferences. No page text or samples. */
internal class RuleSettings(context: Context) {
    private val prefs: SharedPreferences = context.getSharedPreferences("page-rules-v1", Context.MODE_PRIVATE)
    val consented get() = prefs.getBoolean("consent", false)
    val switchedOn get() = consented && prefs.getBoolean("enabled", false)
    val enabled get() = switchedOn && !RuleRunner.owner.isNullOrBlank()
    val mode get() = prefs.getString("mode", "notify") ?: "notify"
    val notifySuccess get() = prefs.getBoolean("notifySuccess", true)
    val hideOnLock get() = prefs.getBoolean("hideOnLock", true)
    val issue get() = prefs.getString("issue", "").orEmpty()
    fun issue(code: String) {
        if (code != issue) prefs.edit().putString("issue", code).apply()
    }

    private fun entries() = runCatching { JSONArray(prefs.getString("rules", "[]")) }.getOrElse { JSONArray() }
    fun rules(): List<RuleData> {
        val arr = entries()
        return (0 until arr.length()).mapNotNull { arr.optJSONObject(it)?.asData() }
    }

    fun state() = JSONObject().put("consented", consented).put("enabled", switchedOn)
        .put("mode", mode).put("notifySuccess", notifySuccess).put("hideOnLock", hideOnLock)
        .put("rules", JSONArray(rules().filter { it["owner"] == RuleRunner.owner })).put("issue", issue)

    fun accept() { prefs.edit().putBoolean("consent", true).apply() }
    fun revoke() { prefs.edit().clear().apply() }

    fun save(input: JSONObject) {
        val modes = setOf("notify", "silent", "auto", "popup")
        require(input.optString("mode") in modes)
        val records = input.getJSONArray("rules")
        val owner = RuleRunner.owner
        require(!owner.isNullOrBlank())
        require(consented || records.length() == 0)
        val ids = mutableSetOf<String>()
        for (i in 0 until records.length()) {
            val r = records.getJSONObject(i)
            require(r.optString("owner") == owner)
            require(r.getString("id").isNotBlank() && ids.add(r.getString("id")))
            require(r.getString("app").isNotBlank())
            require(r.getString("page") in setOf("detail", "success", "custom"))
            require(r.optString("mode", "inherit") in modes + "inherit")
            val fields = r.getJSONObject("fields")
            require(fields.optString("amount").isNotBlank())
            if (fields.has("category") || r.has("receiptCategory")) {
                require(fields.optString("category").isNotBlank() && r.getString("receiptCategory").isNotBlank())
            }
            if (r.optBoolean("inferredDetail")) {
                require(r.getString("page") == "detail" && fields.optString("time").isNotBlank())
                require(!r.optBoolean("verified") && r.optString("mode") != "auto")
            }
            if (r.optBoolean("defaultAccount")) require(r.optInt("accountId") != 0)
        }
        // A save from the active account must never drop another user's rules.
        val previous = entries()
        for (i in 0 until previous.length()) {
            val r = previous.getJSONObject(i)
            if (r.optString("owner") != owner) records.put(r)
        }
        prefs.edit().putBoolean("enabled", consented && input.optBoolean("enabled"))
            .putBoolean("hideOnLock", input.optBoolean("hideOnLock", true))
            .putBoolean("notifySuccess", input.optBoolean("notifySuccess", true))
            .putString("mode", input.getString("mode"))
            .putString("rules", records.toString()).remove("issue").apply()
    }
}
