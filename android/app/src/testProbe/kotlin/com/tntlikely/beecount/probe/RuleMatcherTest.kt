package com.tntlikely.beecount.probe

import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.*
import org.junit.Test

class RuleMatcherTest {
    private val now = LocalDateTime.of(2026, 12, 29, 10, 22, 31)
        .atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
    private val wallet = "wechat"
    private val order = "202612291022310000558831"
    private val channel = "测试卡(6288)"
    private val merchant = "合成纸屋甲"

    private fun receipt(
        detail: Boolean = false,
        success: Boolean = true,
        price: String = "¥28.60",
        name: String = merchant,
        number: String = order,
        payment: String = channel,
        date: String = "2026-12-29 10:22:31",
        id: String = "fixture:id/actual_amount",
        merged: Boolean = false,
        orderLabel: String = "交易单号",
    ): List<ProbeNode> {
        val title = if (detail) "账单详情" else "支付成功"
        val fields = listOfNotNull(
            if (detail && success) "交易状态" to "交易成功" else null,
            "商户名称" to name, "商品金额" to "¥32.60", "商家优惠" to "−¥4.00",
            "实付金额" to price, "付款方式" to payment, "支付时间" to date, orderLabel to number,
        )
        if (merged) {
            val text = title + "\n" + fields.joinToString("\n") { it.first + " " + it.second }
            return listOf(ProbeNode(description = text, resourceId = "fixture:id/summary"))
        }
        val result = mutableListOf(ProbeNode(className = "android.widget.LinearLayout"), ProbeNode(0, text = title))
        for ((label, value) in fields) {
            val parent = result.size
            result.add(ProbeNode(0))
            result.add(ProbeNode(parent, text = label))
            result.add(ProbeNode(parent, text = value, className = "android.widget.TextView",
                resourceId = if (label == "实付金额") id else null))
        }
        return result
    }

    private fun capture(nodes: List<ProbeNode>, app: String = wallet) =
        requireNotNull(RuleMatcher.capture(nodes, app, now))

    private fun candidates(capture: Map<String, Any>) =
        (capture["candidates"] as List<*>).map { it as Map<*, *> }

    private fun fields(nodes: List<ProbeNode>, app: String = wallet) =
        candidates(capture(nodes, app)).associate { it.getValueAsString("field") to it.getValueAsString("selector") }

    private fun Map<*, *>.getValueAsString(key: String) = get(key) as String

    private fun rule(
        nodes: List<ProbeNode> = receipt(),
        app: String = wallet,
        overrides: Map<String, Any> = emptyMap(),
    ) = mapOf("app" to app, "id" to "alpha", "page" to capture(nodes, app).getValue("page"),
        "fields" to fields(nodes, app), "enabled" to true, "channel" to channel) + overrides

    private fun match(
        nodes: List<ProbeNode>,
        rule: Map<String, Any> = rule(),
        app: String = wallet,
    ) = requireNotNull(RuleMatcher.match(nodes, app, listOf(rule), now))

    @Test fun structuredAndMergedSamplesExtractOnlyMappedFields() {
        for (merged in listOf(false, true)) for (detail in listOf(false, true)) {
            val sample = receipt(detail = detail, merged = merged)
            val saved = rule(sample)
            val captured = capture(sample)
            assertFalse(captured.toString().contains(order))
            assertFalse(captured.toString().contains("fixture:id"))
            assertEquals(setOf("amount", "merchant", "time", "channel", "order"), fields(sample).keys)
            assertEquals("28.60", candidates(captured).first().getValueAsString("value"))
            assertEquals(if (detail) "detail" else "success", captured["page"])
            assertTrue(captured.toString().contains("•••• 8831"))
            assertFalse(saved.toString().contains(order))
            assertFalse(saved.toString().contains("28.60"))
            val result = match(sample, saved)
            assertEquals(2860L, result["amountCents"])
            assertEquals(merchant, result["merchant"])
            assertEquals(channel, result["channel"])
            assertEquals(now, result["occurredAt"])
            assertEquals(true, result["safe"])
            assertEquals("", result["reason"])
            assertFalse(result.toString().contains(order))
        }
    }

    @Test fun reusesSelectorsAcrossNewOrderMerchantAndValueButIdentityDependsOnlyOnAppAndOrder() {
        val sample = receipt()
        val other = receipt(name = "小树茶饮", price = "￥1,024.50", number = order + "5")
        assertEquals(fields(sample), fields(other))
        assertEquals(capture(sample)["sampleHash"], RuleMatcher.capture(sample, wallet, now + 10000)!!["sampleHash"])
        assertNotEquals(capture(sample)["sampleHash"], capture(other)["sampleHash"])
        val original = match(sample)
        val result = match(other)
        assertEquals(102450L, result["amountCents"])
        assertEquals("小树茶饮", result["merchant"])
        assertNotEquals(original["orderHash"], result["orderHash"])
        val detail = receipt(detail = true, merged = true)
        assertEquals(original["orderHash"], match(detail, rule(detail))["orderHash"])
        assertNotEquals(original["orderHash"], match(sample, rule(sample, "alipay"), "alipay")["orderHash"])
        assertEquals(original["orderHash"], match(receipt(price = "¥1.00"))["orderHash"])
    }

    @Test fun ignoresUnrelatedPackagesDisabledRulesMismatchedPagesAndKeywords() {
        val sample = receipt()
        assertNull(RuleMatcher.capture(sample, "bank", now))
        assertNull(RuleMatcher.match(sample, "alipay", listOf(rule()), now))
        for (invalid in listOf("enabled" to false, "page" to "detail", "keyword" to "无关商户", "id" to "")) {
            assertNull(RuleMatcher.match(sample, wallet, listOf(rule() + invalid), now))
        }
        assertNull(RuleMatcher.match(receipt(detail = true), wallet, listOf(rule()), now))
        assertNull(RuleMatcher.match(sample, wallet, emptyList(), now))
    }

    @Test fun keywordOverridesGenericButEquallySpecificRulesBlockBooking() {
        val sample = receipt()
        val generic = rule()
        val specific = generic + mapOf("id" to "beta", "keyword" to "纸屋")
        val second = generic + mapOf("id" to "gamma", "keyword" to "合成")
        val chosen = requireNotNull(RuleMatcher.match(sample, wallet, listOf(generic, specific), now))
        assertEquals("beta", chosen["ruleId"])
        assertEquals(true, chosen["safe"])
        val conflict = requireNotNull(RuleMatcher.match(sample, wallet, listOf(generic, specific, second), now))
        assertEquals("conflict", conflict["reason"])
        assertEquals(false, conflict["safe"])
        assertEquals(0L, conflict["amountCents"])
    }

    @Test fun ambiguousMissingOrMovedAmountNeverFallsBackToOtherPrices() {
        val sample = receipt()
        val saved = rule()
        for (bad in listOf(
            receipt(id = "fixture:id/other"),
            receipt(price = ""),
            receipt(price = "¥20.00 或 ¥33.00"),
            sample + ProbeNode(text = "实付金额 ¥199.00"),
            sample + ProbeNode(text = "实付金额 ¥28.60"),
            sample.map { if (it.text == "实付金额") it.copy(text = "支付金额") else it },
        )) {
            val result = match(bad, saved)
            assertEquals(false, result["safe"])
            assertEquals(0L, result["amountCents"])
        }
        val conflicting = sample + ProbeNode(text = "交易金额 ¥32.60")
        val original = capture(conflicting)
        assertEquals("实付金额", candidates(original).first()["label"])
        assertEquals(2860L, match(conflicting, saved)["amountCents"])
        assertEquals(0L, match(conflicting, rule(conflicting))["amountCents"])
    }

    @Test fun negativeStatusesSensitivePagesAndChatCannotProduceSamples() {
        val saved = rule()
        for (blocker in listOf("输入支付密码", "收款码", "聊天信息", "点击发送消息", "验证码", "交易关闭",
            "退款成功", "部分退款", "提现", "已撤销", "交易失败", "转账详情", "账单列表", "未付款")) {
            val nodes = receipt() + ProbeNode(description = blocker)
            assertNull(blocker, RuleMatcher.capture(nodes, wallet, now))
            assertNull(blocker, RuleMatcher.match(nodes, wallet, listOf(saved), now))
        }
        for (bad in listOf(
            listOf(ProbeNode(text = "朋友说支付成功，实付金额 ¥41.00")),
            listOf(ProbeNode(text = "实付金额 ¥8.80")),
            receipt() + ProbeNode(sensitive = true),
            receipt() + ProbeNode(text = "1".repeat(4097)),
            receipt() + List(501) { ProbeNode() },
        )) assertNull(RuleMatcher.capture(bad, wallet, now))
    }

    @Test fun invalidAmountsForeignCurrencyAndUnknownUnitsNeverAutoBook() {
        for (bad in listOf("¥0", "+¥15", "¥+11.00", "¥2.345", "￥12,34.5", "¥1.00 ¥2.00", "¥9e6",
            "99999999999999999999", "-¥-32.00", "USD 100", "1分", "$99")) {
            val result = match(receipt(price = bad))
            assertEquals(bad, 0L, result["amountCents"])
            assertEquals(bad, false, result["safe"])
        }
        val generic = match(receipt(price = "21.40"))
        assertEquals("currency", generic["reason"])
        assertEquals(2140L, generic["amountCents"])
        assertEquals("currency", match(receipt() + ProbeNode(text = "日元"))["reason"])
        for (good in listOf("−¥1,002.90", "￥-1,002.90", "－ 1,002.90 元", "1002.9元")) {
            assertEquals(good, 100290L, match(receipt(price = good))["amountCents"])
        }
    }

    @Test fun missingAmbiguousOrChangedContextForcesReview() {
        val saved = rule()
        val selectors = fields(receipt())
        val noOrder = saved + ("fields" to (selectors - "order"))
        assertEquals("missingOrder", match(receipt(), noOrder)["reason"])
        val noTime = saved + ("fields" to (selectors - "time"))
        assertEquals("missingTime", match(receipt(), noTime)["reason"])
        assertEquals("channel", match(receipt(payment = "另一张卡(3533)"))["reason"])
        assertEquals("channel", match(receipt(), saved - "channel")["reason"])
        for (date in listOf("12月29日 10:22:31", "2026-02-31 10:22:31", "2026-12-29 24:61:61")) {
            assertEquals("missingTime", match(receipt(date = date))["reason"])
        }
        val history = receipt(detail = true, success = false)
        assertEquals("history", match(history, rule(history))["reason"])
        val partial = match(receipt(number = "2026*****8831"))
        assertEquals("", partial["orderHash"])
        assertEquals("missingOrder", partial["reason"])
        val local = receipt(orderLabel = "商户订单号")
        assertEquals("missingOrder", match(local, rule(local))["reason"])
        assertEquals("changed", match(receipt(name = "6220000000123456"))["reason"])
    }

    @Test fun paymentBalanceLabelAndDuplicateDescriptionsStaySingleAndDoNotMixWithDiscount() {
        for (merged in listOf(true, false)) {
            val nodes = receipt(payment = "余额宝", merged = merged).map { it.copy(description = it.description ?: it.text) }
            val saved = rule(nodes) + ("channel" to "余额宝")
            assertEquals(5, candidates(capture(nodes)).size)
            val result = match(nodes, saved)
            assertEquals("余额宝", result["channel"])
            assertEquals(2860L, result["amountCents"])
            assertEquals(true, result["safe"])
        }
    }

    @Test fun repeatedEventsGenerateTheSameStableHashAndTime() {
        val sample = receipt(merged = true)
        val saved = rule(sample)
        val first = match(sample, saved)
        repeat(100) { assertEquals(first, match(sample, saved)) }
    }

    @Test fun previewUsesDetachedTypedFieldsAndCannotBeReassignedToAnotherApp() {
        val sample = receipt()
        val parsed = requireNotNull(ReceiptParser.parse(sample, wallet))
        assertEquals(capture(sample), RuleMatcher.captureReceipt(parsed, wallet, now))
        assertEquals(match(sample), RuleMatcher.matchReceipt(parsed, wallet, listOf(rule()), now))
        assertNull(RuleMatcher.captureReceipt(parsed, "alipay", now))
        assertNull(RuleMatcher.matchReceipt(parsed, "alipay", listOf(rule(sample, "alipay")), now))
        assertTrue(parsed.fields.none { it.value.contains(order) || it.selector.contains("fixture:id") })
    }

    @Test fun twoEqualPaymentsWithinOneDescriptionMustNotCollapseToOne() {
        val merged = receipt(merged = true)
        val duplicate = listOf(merged.first().copy(description = merged.first().description + "\n实付金额 ￥28.60"))
        assertEquals("ambiguous", match(duplicate, rule(merged))["reason"])
        assertEquals("ambiguous", match(receipt() + ProbeNode(text = "交易号 1234567890"))["reason"])
        assertEquals("", match(receipt(number = "2026-12-29"))["orderHash"])
    }

    @Test fun splitAndMergedControlPropertiesSupportLabelsWithoutUsingGlobalIndexes() {
        val mergedLabel = listOf(
            ProbeNode(text = "支付成功"),
            ProbeNode(description = "实付金额", text = "￥27.42"),
            ProbeNode(text = "商户名称", description = "新店"),
        )
        val captured = candidates(capture(mergedLabel))
        assertEquals("27.42", captured.first()["value"])
        assertEquals("新店", captured.last()["value"])
        val moved = listOf(ProbeNode(text = "可选活动入口")) + mergedLabel
        assertEquals(fields(mergedLabel), fields(moved))
        for (i in listOf("优惠金额", "余额", "商品原价", "抵扣金额", "手续费金额", "立减金额")) {
            assertNull(i, RuleMatcher.capture(listOf(ProbeNode(text = "支付成功"), ProbeNode(text = i),
                ProbeNode(text = "¥1.00")), wallet, now))
        }
    }

    @Test fun unlabelledSemanticControlsCanBeMappedWithoutExportingUnrelatedText() {
        val silent = listOf(
            ProbeNode(text = "付款成功"),
            ProbeNode(text = "¥63.48", resourceId = "fixture:id/actual_amount"),
            ProbeNode(text = "示范商店", resourceId = "fixture:id/merchant_name"),
            ProbeNode(text = channel, resourceId = "fixture:id/pay_method"),
            ProbeNode(text = order, resourceId = "fixture:id/trade_no"),
            ProbeNode(text = "2026年12月29日 10:22:31", resourceId = "fixture:id/pay_time"),
            ProbeNode(text = "其他个人资料", resourceId = "fixture:id/unknown"),
        )
        val sample = capture(silent)
        assertEquals(5, candidates(sample).size)
        assertFalse(sample.toString().contains("其他个人资料"))
        assertFalse(sample.toString().contains("fixture:id/"))
        val saved = rule(silent)
        assertEquals(true, match(silent, saved)["safe"])
        val changed = silent.map { if (it.text == "示范商店") it.copy(text = "春天茶室") else it }
        assertEquals("春天茶室", match(changed, saved)["merchant"])
        val labelled = listOf(ProbeNode(text = "支付成功"), ProbeNode(text = "商品原价"), silent[1])
        assertNull(RuleMatcher.capture(labelled, wallet, now))
    }

    @Test fun walletTemplatesKeepFieldsAndTransactionIdentityAcrossTwentyOrdersEach() {
        val distinct = mutableSetOf<String>()
        for (app in listOf("wechat", "alipay")) for (merged in listOf(false, true)) {
            val rules = listOf(false, true).map { detail ->
                rule(receipt(detail = detail, merged = merged), app,
                    mapOf("id" to if (detail) "details" else "payment"))
            }
            for (index in 1..20) {
                val price = "¥${index + 5}.17"
                val shop = "合成店铺${index}"
                val number = "2026122910223100" + index.toString().padStart(8, '0')
                val hashes = listOf(false, true).map { detail ->
                    val nodes = receipt(detail = detail, name = shop, price = price,
                        number = number, merged = merged)
                    val match = requireNotNull(RuleMatcher.match(nodes, app, rules, now))
                    assertEquals(if (detail) "details" else "payment", match["ruleId"])
                    assertEquals((index + 5) * 100L + 17L, match["amountCents"])
                    assertEquals(shop, match["merchant"])
                    assertEquals(channel, match["channel"])
                    assertEquals(now, match["occurredAt"])
                    assertTrue(match["reason"].toString(), match["safe"] == true)
                    match.getValue("orderHash") as String
                }
                assertEquals(hashes.first(), hashes.last())
                assertTrue(hashes.first().isNotBlank())
                distinct.add(hashes.first())
            }
        }
        // An order survives switching between a merged and a split view, never between wallets.
        assertEquals(40, distinct.size)
    }

    @Test fun arbitraryAppPaymentScreenCapturesAnyElementAndAutoMatchesNextPayment() {
        val pkg = "com.sankuai.meituan"
        val firstScreen = listOf(
            ProbeNode(text = "支付成功", resourceId = "mt:id/title"),
            ProbeNode(text = "¥38.50", resourceId = "mt:id/pay_amount"),
            ProbeNode(text = "楼下咖啡馆", resourceId = "mt:id/shop"),
            ProbeNode(text = "招商银行(8899)", resourceId = "mt:id/card"),
            ProbeNode(text = "2026-12-31 16:50:00", resourceId = "mt:id/time"),
            ProbeNode(text = "申请退款", resourceId = "mt:id/refund_btn"),
        )
        val sample = requireNotNull(RuleMatcher.capture(firstScreen, pkg, now, allowGeneric = true))
        assertEquals(pkg, sample["app"])
        assertEquals("custom", sample["page"])
        val items = candidates(sample)
        val amountSel = items.first { it["field"] == "amount" && it["value"] == "38.50" }["selector"] as String
        val merchantSel = items.first { it["field"] == "merchant" && it["value"] == "楼下咖啡馆" }["selector"] as String
        // Timestamp must not be offered as a fake amount candidate.
        assertFalse(items.any { it["field"] == "amount" && it["value"] == "2026.00" })

        val savedRule = mapOf(
            "id" to "custom-mt",
            "app" to pkg,
            "page" to "custom",
            "enabled" to true,
            "defaultAccount" to true,
            "accountId" to 1,
            "pageAnchors" to sample["pageAnchors"]!!,
            "fields" to mapOf("amount" to amountSel, "merchant" to merchantSel),
        )
        val nextPayment = listOf(
            ProbeNode(text = "支付成功", resourceId = "mt:id/title"),
            ProbeNode(text = "¥52.00", resourceId = "mt:id/pay_amount"),
            ProbeNode(text = "便利店晚餐", resourceId = "mt:id/shop"),
            ProbeNode(text = "申请退款", resourceId = "mt:id/refund_btn"),
        )
        val matched = requireNotNull(RuleMatcher.match(nextPayment, pkg, listOf(savedRule), now + 60000))
        assertEquals("custom-mt", matched["ruleId"])
        assertEquals(5200L, matched["amountCents"])
        assertEquals("便利店晚餐", matched["merchant"])
        assertEquals(true, matched["safe"])
        assertEquals("", matched["reason"])

        // Unrelated home feed in the same app without the page anchor must not fire.
        val homeFeed = listOf(
            ProbeNode(text = "首页推荐", resourceId = "mt:id/title"),
            ProbeNode(text = "¥9.90", resourceId = "mt:id/pay_amount"),
            ProbeNode(text = "广告", resourceId = "mt:id/shop"),
        )
        assertNull(RuleMatcher.match(homeFeed, pkg, listOf(savedRule), now + 120000))
    }
}
