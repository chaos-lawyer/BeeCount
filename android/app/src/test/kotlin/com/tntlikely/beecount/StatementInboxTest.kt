package com.tntlikely.beecount

import java.time.Instant
import org.junit.Assert.*
import org.junit.Test

class StatementInboxTest {
    private val owner = mapOf(
        "baseUrl" to "https://example.test/cloud", "apiPrefix" to "/api/v1",
        "userId" to "user-a",
        "sessionKey" to "beecount_cloud_session_2c05900d88dc8d583776bcacc250c2c1f0e43a69",
        "title" to "Title", "body" to "Body", "channelName" to "Name",
    )
    private val source = checkNotNull(StatementSource.from(owner))
    private val first = "00000000-0000-4000-a000-000000000001"
    private val second = "00000000-0000-4000-a000-000000000002"
    private val third = "00000000-0000-4000-a000-000000000003"

    @Test fun bindsThePreferenceKeyToTheConfiguredServerAndApiPrefix() {
        assertEquals("https://example.test/cloud/api/v1/reconciliation/inbox", source.inbox.toString())
        assertNull(StatementSource.from(owner + ("baseUrl" to "https://other.test")))
        assertNull(StatementSource.from(owner + ("apiPrefix" to "/api/v2")))
        assertNull(StatementSource.from(owner - "sessionKey"))
        assertFalse(source.sameAccount(StatementSource.from(owner + ("userId" to "user-b"))))
        assertTrue(source.sameAccount(StatementSource.from(owner + ("title" to "Updated"))))
        val extra = owner + ("accessToken" to "synthetic")
        assertEquals(owner, StatementSource.from(extra)?.fields)
        assertEquals(mapOf(
            "baseUrl" to "https://example.test/cloud", "apiPrefix" to "/api/v1",
            "userId" to "user-a", "statementId" to first,
        ), source.tap(first))
    }

    @Test fun usesOnlyTheCurrentOwnersSessionAndPrefersTheLimitedCredential() {
        val now = Instant.parse("2026-07-01T00:00:00Z")
        val raw = """{"userId":"user-a","accessToken":"access","refreshToken":"refresh",
            "accessTokenExpiresAt":"2026-07-01T00:00:00.000001Z"}"""
        assertNull(source.session(null))
        assertNull(source.session(raw.replace("user-a", "user-b")))
        val session = checkNotNull(source.session(raw))
        assertEquals("access", StatementSource.token(session, now))
        assertNull(StatementSource.token(session, now.plusNanos(1000)))
        session.put("statementInboxToken", "inbox")
        assertEquals("inbox", StatementSource.token(session, now))
        assertEquals("inbox", StatementSource.token(session, now.plusSeconds(60)))
        session.put("statementInboxToken", "").put("accessTokenExpiresAt", "invalid")
        assertNull(StatementSource.token(session, now))
    }

    @Test fun onlyValidCompleteResponsesCanClearOrReplaceAlerts() {
        assertEquals(emptyList<String>(), StatementSource.parseIds("""{"statement_ids":[]}"""))
        assertEquals(listOf(second, first), StatementSource.parseIds(
            """{"statement_ids":["$second","$first","$second"]}"""))
        for (invalid in listOf("{}", "invalid", """{"statement_ids":null}""",
            """{"statement_ids":["$first",null]}""", """{"statement_ids":["1-2-3-4-5"]}""",
            """{"statement_ids":["https://other.test"]}""")) {
            assertNull(StatementSource.parseIds(invalid))
        }
    }

    @Test fun everyNotificationOpensOnlyItsStatementOnceAcrossRestarts() {
        val alerts = StatementAlerts(mutableMapOf())
        val ids = listOf(first, second)
        val posted = mutableListOf<String>()
        alerts.reconcile(ids, { fail() }, { 8 }, posted::add)
        assertEquals(2, posted.size)
        assertNotEquals(posted[0].hashCode(), posted[1].hashCode())
        val restored = StatementAlerts(alerts.entries.toMutableMap())
        assertNull(restored.consume(""))
        assertNull(restored.consume(first))
        assertNull(restored.consume("forged"))
        assertEquals(second, restored.consume(posted[1]))
        assertNull(restored.consume(posted[1]))
        assertEquals(first, restored.consume(posted[0]))
        restored.reconcile(ids.reversed(), { fail() }, { 8 }, posted::add)
        assertEquals(2, posted.size)
    }

    @Test fun permissionDenialFailuresAndCapacityNeverMarkUnpostedIdsAsDelivered() {
        val alerts = StatementAlerts(mutableMapOf())
        val ids = listOf(first, second, third)
        val posted = mutableListOf<String>()
        alerts.reconcile(ids, { fail() }, { 0 }, posted::add)
        alerts.reconcile(ids, { fail() }, { 8 }, { false })
        assertTrue(alerts.entries.isEmpty())
        alerts.reconcile(ids, { fail() }, { 1 }, posted::add)
        assertEquals(setOf(first), alerts.entries.keys)
        alerts.reconcile(ids, { fail() }, { 2 }, posted::add)
        assertEquals(ids.toSet(), alerts.entries.keys)
        assertEquals(3, posted.size)
    }

    @Test fun resolvingAStatementCancelsOnlyItsOutstandingNotification() {
        val alerts = StatementAlerts(mutableMapOf())
        val posted = mutableListOf<String>()
        val cancelled = mutableListOf<Int>()
        alerts.reconcile(listOf(first, second, third), { fail() }, { 8 }, posted::add)
        assertEquals(first, alerts.consume(posted[0]))
        alerts.reconcile(listOf(third), { cancelled.add(it) }, { 8 }, posted::add)
        assertEquals(listOf(posted[1].hashCode()), cancelled)
        assertNull(alerts.consume(posted[1]))
        assertEquals(third, alerts.consume(posted[2]))
        assertEquals(3, posted.size)
    }
}
