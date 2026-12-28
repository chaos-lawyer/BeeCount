package com.tntlikely.beecount

import java.security.MessageDigest
import java.time.Instant
import java.util.UUID
import okhttp3.HttpUrl
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import org.json.JSONObject

/** Only the server identity and localized notification copy persist in native preferences. */
internal class StatementSource private constructor(
    val fields: Map<String, String>,
    val inbox: HttpUrl,
) {
    val sessionKey = fields.getValue("sessionKey")

    fun sameAccount(other: StatementSource?) = other != null &&
        identity.all { fields[it] == other.fields[it] }

    fun tap(id: String) = fields.filterKeys { it in identity } + ("statementId" to id)

    fun session(raw: String?): JSONObject? = raw?.let {
        runCatching { JSONObject(it) }.getOrNull()?.takeIf { json ->
            json.opt("userId") == fields["userId"]
        }
    }

    companion object {
        private val identity = listOf("baseUrl", "apiPrefix", "userId")
        private val keys = identity + listOf("sessionKey", "title", "body", "channelName")

        fun from(raw: Map<*, *>): StatementSource? {
            val fields = keys.associateWith {
                (raw[it] as? String)?.takeIf { s -> s.isNotBlank() || it == "apiPrefix" }
                    ?: return null
            }
            val base = fields.getValue("baseUrl")
            val prefix = fields.getValue("apiPrefix")
            if (prefix.isNotEmpty() && !prefix.startsWith('/')) return null
            val url = "$base$prefix/reconciliation/inbox".toHttpUrlOrNull() ?: return null
            if (url.username.isNotEmpty() || url.password.isNotEmpty() ||
                url.query != null || url.fragment != null) return null

            // Match the existing Dart _sessionStorageKey. A stale key must never authorize
            // sending credentials for one server to another.
            val digest = MessageDigest.getInstance("SHA-1").digest("$base|$prefix".toByteArray())
                .joinToString("") { "%02x".format(it) }
            if (fields["sessionKey"] != "beecount_cloud_session_$digest") return null
            return StatementSource(fields, url)
        }

        fun token(session: JSONObject?, now: Instant = Instant.now()): String? {
            if (session == null) return null
            (session.opt("statementInboxToken") as? String)?.takeIf { it.isNotBlank() }?.let {
                return it
            }
            val expires = session.opt("accessTokenExpiresAt") as? String ?: return null
            if (runCatching { Instant.parse(expires).isAfter(now) }.getOrNull() != true) return null
            return (session.opt("accessToken") as? String)?.takeIf { it.isNotBlank() }
        }

        // A malformed response must never be mistaken for an empty inbox.
        fun parseIds(raw: String): List<String>? = runCatching {
            val ids = JSONObject(raw).getJSONArray("statement_ids")
            List(ids.length()) { index ->
                val id = ids.get(index) as String
                require(UUID.fromString(id).toString() == id)
                id
            }.distinct()
        }.getOrNull()
    }
}

/** Entries survive dismissal and process death, until the server removes the statement.
 * A consumed nonce becomes empty so a replay cannot reopen the statement. */
internal class StatementAlerts(val entries: MutableMap<String, String>) {
    fun consume(nonce: String): String? {
        if (nonce.isBlank()) return null
        val id = entries.entries.firstOrNull { it.value == nonce }?.key ?: return null
        entries[id] = ""
        return id
    }

    fun reconcile(
        ids: List<String>,
        cancel: (Int) -> Unit,
        available: () -> Int,
        notify: (String) -> Boolean,
    ) {
        val active = ids.toSet()
        for (id in entries.keys - active) {
            val nonce = entries.getValue(id)
            if (nonce.isNotEmpty()) cancel(nonce.hashCode())
            entries.remove(id)
        }
        val used = entries.values.mapTo(mutableSetOf()) { it.hashCode() }
        var remaining = available()
        for (id in ids) {
            if (remaining <= 0) break
            if (id in entries) continue
            var nonce: String
            do {
                nonce = UUID.randomUUID().toString()
            } while (!used.add(nonce.hashCode()))
            if (!notify(nonce)) break
            entries[id] = nonce
            remaining--
        }
    }
}
