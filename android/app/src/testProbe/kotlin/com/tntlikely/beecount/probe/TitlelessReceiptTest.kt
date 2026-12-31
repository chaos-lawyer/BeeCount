package com.tntlikely.beecount.probe

import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.*
import org.junit.Test

class TitlelessReceiptTest {
    private val wallets = listOf("alipay", "wechat")
    private val time = "2026-12-29 10:22:31"
    private val now = LocalDateTime.of(2026, 12, 29, 10, 22, 31)
        .atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
    private val unrelated = "合成样本备注甲"

    // Reproduce the redacted node relationships, with entirely synthetic values.
    private fun sample(app: String, at: String = time): MutableList<ProbeNode> {
        val nodes = MutableList(if (app == "alipay") 77 else 65) { index ->
            val parent = when {
                app == "alipay" && index in 6..13 -> 5
                app == "wechat" && index in 28..29 -> 27
                app == "wechat" && index in 32..42 -> 31
                else -> 0
            }
            ProbeNode(parent, className = "android.view.View")
        }
        nodes[0] = ProbeNode(className = "android.webkit.WebView")
        nodes[1] = ProbeNode(0, text = unrelated, hasId = true, resourceId = "fixture:id/private_note")
        if (app == "alipay") {
            nodes[10] = nodes[10].copy(text = "-12.30")
            nodes[13] = ProbeNode(5, text = at, className = "android.widget.LinearLayout")
            nodes[14] = ProbeNode(13, text = at, className = "android.widget.TextView")
        } else {
            fun text(parent: Int, value: String) = ProbeNode(parent, text = value, className = "android.widget.TextView")
            nodes[29] = text(27, "￥12.30")
            nodes[35] = text(31, "商户名称：合成纸店")
            nodes[38] = text(31, at)
            nodes[41] = text(31, "账户余额")
            nodes[42] = text(31, "￥689.20")
        }
        return nodes
    }

    private fun capture(app: String) = requireNotNull(RuleMatcher.capture(sample(app), app, now))
    private fun candidates(captured: Map<String, Any>) =
        (captured.getValue("candidates") as List<*>).map { it as Map<*, *> }

    private fun bindings(app: String) = candidates(capture(app)).associate {
        (it["field"] as String) to (it["selector"] as String)
    }

    private fun rule(app: String, fields: Map<String, String> = bindings(app)) = mapOf(
        "app" to app, "id" to "review", "enabled" to true, "page" to "detail",
        "inferredDetail" to true, "fields" to fields,
    )

    @Test fun diagnosticHitsKeepBothTimeNodesAndClassifyBalanceSeparately() {
        for (app in wallets) {
            val report = ProbeAnalyzer.analyze(sample(app))
            assertEquals("unknown", report["page"])
            assertEquals(true, report["web"])
            assertEquals(if (app == "alipay") 77 else 65, report["total"])
            val hits = (report["hits"] as List<*>).map { row ->
                val hit = row as Map<*, *>
                listOf("node", "parent", "field", "kind", "source", "via").joinToString("/") { hit[it].toString() }
            }
            val expected = if (app == "alipay") listOf(
                "10/5/amount/view/text/direct", "13/5/time/group/text/direct", "14/13/time/text/text/direct",
            ) else listOf(
                "29/27/amount/text/text/direct", "35/31/merchant/text/text/merged",
                "38/31/time/text/text/direct", "42/31/balance/text/text/adjacent",
            )
            assertEquals(expected, hits)
        }
    }

    @Test fun samplesExposeOnlyBindableReceiptValuesAndCollapseMirroredTime() {
        for (app in wallets) {
            val captured = capture(app)
            assertEquals("detail", captured["page"])
            assertEquals(true, captured["inferredDetail"])
            val rows = candidates(captured)
            val expected = mutableMapOf("amount" to "12.30", "time" to time)
            if (app == "wechat") expected["merchant"] = "合成纸店"
            assertEquals(expected.size, rows.size)
            assertEquals(expected, rows.associate { it["field"] to it["value"] })
            assertTrue(bindings(app).values.all { it.isNotBlank() })
            for (secret in listOf(unrelated, "fixture:id", "689.20")) {
                assertFalse(captured.toString().contains(secret))
            }
        }
    }

    @Test fun matchingAnotherReceiptReadsNewValuesButNeverApprovesItForAutomaticBooking() {
        for (app in wallets) {
            val saved = rule(app) + mapOf("mode" to "auto", "verified" to true)
            val next = sample(app, "2026-12-29 10:22:32")
            val index = if (app == "alipay") 10 else 29
            next[index] = next[index].copy(text = next[index].text!!.replace("12.30", "43.21"))
            val result = requireNotNull(RuleMatcher.match(next, app, listOf(saved), now + 1000))
            assertEquals("detail", result["page"])
            assertEquals(4321L, result["amountCents"])
            assertEquals(now + 1000, result["occurredAt"])
            assertEquals("", result["orderHash"])
            assertEquals(false, result["safe"])
            assertTrue((result["reason"] as String).isNotBlank())
            assertFalse(result.toString().contains(unrelated))
        }
    }

    @Test fun matchingRequiresAnOptedInDetailRuleWithBothSelectors() {
        for (app in wallets) {
            val nodes = sample(app)
            val fields = bindings(app)
            val saved = rule(app, fields)
            val original = (saved - "inferredDetail") + ("id" to "original")
            val invalid = listOf(
                original, saved + ("inferredDetail" to false), saved + ("page" to "success"),
                saved + ("enabled" to false), rule(app, fields - "amount"), rule(app, fields - "time"),
                rule(app, fields + ("amount" to "moved")), rule(app, fields + ("time" to "moved")),
            )
            for (candidate in invalid) {
                assertNull(RuleMatcher.match(nodes, app, listOf(candidate), now))
            }
            val combined = requireNotNull(RuleMatcher.match(nodes, app, listOf(original, saved), now))
            assertEquals("review", combined["ruleId"])
            assertEquals(1230L, combined["amountCents"])
            for (title in listOf("账单详情", "支付成功")) {
                val explicit = nodes + ProbeNode(0, text = title)
                assertNull(RuleMatcher.match(explicit, app, listOf(saved), now))
            }
        }
    }

    @Test fun nonWebViewsAndUnsafeOrAmbiguousSamplesAreRejectedAtBothStages() {
        for (app in wallets) {
            val saved = rule(app)
            val nodes = sample(app)
            fun reject(case: String, input: List<ProbeNode>) {
                assertNull("$app capture $case", RuleMatcher.capture(input, app, now))
                assertNull("$app match $case", RuleMatcher.match(input, app, listOf(saved), now))
            }
            reject("non-web", nodes.toMutableList().apply {
                this[0] = ProbeNode(className = "android.widget.FrameLayout")
            })
            reject("sensitive", nodes + ProbeNode(0, sensitive = true))
            for (blocker in listOf("请输入支付密码", "聊天信息", "交易失败", "待支付", "退款成功", "账单列表",
                "￥12.30", "￥43.21", "2026-12-29 10:22:59")) {
                reject(blocker, nodes + ProbeNode(0, description = blocker))
            }
            reject("missing time", sample(app, ""))
            val index = if (app == "alipay") 10 else 29
            for (value in listOf("", "账户余额 ￥12.30", "+12.30", "+￥12.30", "￥+12.30", "USD 12.30")) {
                reject("amount $value", nodes.toMutableList().apply { this[index] = nodes[index].copy(text = value) })
            }
        }
    }

    @Test fun conflictingParentAndChildTimesCannotBeCollapsed() {
        val nodes = sample("alipay")
        nodes[14] = nodes[14].copy(text = "2026-12-29 10:22:32")
        assertNull(RuleMatcher.capture(nodes, "alipay", now))
        assertNull(RuleMatcher.match(nodes, "alipay", listOf(rule("alipay")), now))
    }

    @Test fun pickerRequiresVisibleUniqueBindingsWithoutExportingCoordinates() {
        val app = "wechat"
        val visible = sample(app).map { it.copy(bounds = FieldBounds(3, 40, 10, 160, 60)) }
        fun read(input: List<ProbeNode>) = requireNotNull(ReceiptParser.parse(input, app, allowInferredDetail = true))
        val receipt = read(visible)
        val fields = bindings(app)
        assertTrue(RuleMatcher.validPick(receipt, fields))
        assertTrue(RuleMatcher.validPick(receipt, fields - "merchant"))
        assertFalse(RuleMatcher.validPick(receipt, fields - "time"))
        assertFalse(RuleMatcher.validPick(receipt, fields - "amount"))
        assertFalse(RuleMatcher.validPick(receipt, fields + ("amount" to fields.getValue("time"))))
        assertFalse(RuleMatcher.validPick(receipt, fields + ("order" to "missing")))
        assertFalse(RuleMatcher.validPick(read(sample(app)), fields))
        val duplicate = Receipt(app, "detail", false, receipt.fields + receipt.fields.first(), "", true)
        assertFalse(RuleMatcher.validPick(duplicate, fields))
        val json = RuleMatcher.captureReceipt(receipt, app, now)
        assertEquals(capture(app), json)
        assertFalse(json.toString().contains("bounds"))
    }

    @Test fun bankMappingFollowsTheSelectedElementAndTheExactPaymentValue() {
        val app = "wechat"
        fun page(value: String) = sample(app) + ProbeNode(31, text = value)
        fun channels(nodes: List<ProbeNode>) = candidates(requireNotNull(RuleMatcher.capture(nodes, app, now)))
            .filter { it["field"] == "channel" }
        val bank = "中国银行"
        val channel = channels(page(bank)).single()
        assertEquals(bank, channel["value"])
        val fields = bindings(app) + ("channel" to channel["selector"] as String)
        val boc = rule(app, fields) + mapOf("id" to "boc", "accountId" to 11, "channel" to bank)
        val icbc = boc + mapOf("id" to "icbc", "accountId" to 22, "channel" to "工商银行")
        fun resolve(value: String, vararg rules: Map<String, Any>) = requireNotNull(
            RuleMatcher.match(page(value), app, rules.toList(), now))
        assertEquals("boc", resolve(bank, icbc, boc)["ruleId"])
        assertEquals("icbc", resolve("工商银行", icbc, boc)["ruleId"])
        assertEquals("icbc", resolve("ICBC", boc, icbc + ("channel" to "icbc"))["ruleId"])
        assertEquals("conflict", resolve("ICBC", boc, icbc)["reason"])
        val fixed = boc + mapOf("id" to "fixed", "accountId" to 33, "defaultAccount" to true)
        val other = "建设银行"
        assertEquals("boc", resolve(bank, fixed, boc, icbc)["ruleId"])
        assertEquals("icbc", resolve("工商银行", fixed, boc, icbc)["ruleId"])
        assertEquals("fixed", resolve(other, boc, icbc, fixed)["ruleId"])
        assertEquals("fixed", resolve(other, fixed, boc)["ruleId"])
        assertEquals("boc", resolve(bank, boc, icbc + ("accountId" to 0))["ruleId"])
        assertEquals("icbc", resolve(other, boc, icbc + ("accountId" to 0))["ruleId"])
        val card = boc + ("channel" to "中国银行 (1234)")
        assertEquals("boc", resolve("中国银行（1234）", icbc, card)["ruleId"])
        assertEquals("conflict", resolve("中国银行（2345）", icbc, card)["reason"])
        assertEquals("conflict", resolve(bank, fixed, fixed + ("id" to "two"))["reason"])
        assertEquals(false, resolve(bank, boc)["safe"])
        assertEquals("conflict", resolve("中国银行（1234）", boc, icbc)["reason"])
        assertEquals("conflict", resolve(bank, boc, boc + ("id" to "second"))["reason"])
        assertEquals("", resolve("付款方式：中国银行", boc)["channel"])
        assertEquals("工商银行", resolve("工商银行", boc)["channel"])
        assertEquals("中国银行储蓄卡(1234)", channels(page("中国银行储蓄卡(1234)")).single()["value"])
        for (value in listOf("中国银行 6222222222222222", "中国银行（123456）", "商户名称：中国银行", "无关说明")) {
            val input = sample(app).also { it[35] = ProbeNode(31, text = value) }
            assertTrue(channels(input).isEmpty())
        }
        assertTrue(channels(page(bank) + ProbeNode(31, text = "工商银行")).isEmpty())
        assertEquals("工商银行", channels(page(bank) + ProbeNode(31, text = "支付方式：工商银行")).single()["value"])
    }

    @Test fun explicitlyChosenCategoryMustMatchAtTheSameElement() {
        val app = "wechat"
        fun page(text: String) = sample(app) + ProbeNode(31, text = text)
        val nodes = page("交易分类：美食")
        val slot = candidates(requireNotNull(RuleMatcher.capture(nodes, app, now)))
            .single { it["field"] == "category" }
        assertEquals("美食", slot["value"])
        val fields = bindings(app) + ("category" to slot["selector"] as String)
        val food = rule(app, fields) + mapOf("receiptCategory" to "美食", "id" to "food")
        val travel = food + mapOf("receiptCategory" to "交通", "id" to "travel")
        val fallback = rule(app)
        assertEquals("food", RuleMatcher.match(nodes, app, listOf(fallback, travel, food), now)?.get("ruleId"))
        assertEquals("travel", RuleMatcher.match(page("交易分类：交通"), app, listOf(food, travel), now)?.get("ruleId"))
        assertNull(RuleMatcher.match(sample(app), app, listOf(food), now))
        assertNull(RuleMatcher.match(nodes + ProbeNode(31, text = "交易分类：美食"), app, listOf(food), now))
        assertNull(RuleMatcher.match(page("交易分类：交通"), app, listOf(food), now))
        assertEquals("review", RuleMatcher.match(page("交易分类：交通"), app, listOf(food, fallback), now)?.get("ruleId"))
        assertNull(RuleMatcher.match(nodes, app, listOf(food - "receiptCategory"), now))
        for (bad in listOf("分类：123456789", "交易分类：美食 123456", "分类：未分类")) {
            assertFalse(candidates(requireNotNull(RuleMatcher.capture(page(bad), app, now))).any { it["field"] == "category" })
        }
    }
}
