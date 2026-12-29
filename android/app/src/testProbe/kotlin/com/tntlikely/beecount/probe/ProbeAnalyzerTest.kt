package com.tntlikely.beecount.probe

import org.junit.Assert.*
import org.junit.Test

class ProbeAnalyzerTest {
    private fun sample(vararg values: String) =
        ProbeAnalyzer.analyze(values.map { ProbeNode(text = it) })

    private fun counts(report: Map<String, Any>) = report.getValue("counts") as Map<*, *>
    private fun hits(report: Map<String, Any>) =
        (report.getValue("hits") as List<*>).map { it as Map<*, *> }

    @Test fun separateViewsReportValueLocationAndSourceWithoutSavingContent() {
        val report = ProbeAnalyzer.analyze(listOf(
            ProbeNode(className = "com.example.private.WebView"),
            ProbeNode(0, text = "支付成功"),
            ProbeNode(0, text = "实付金额"),
            ProbeNode(0, description = "￥1,208.01", className = "android.widget.TextView", hasId = true),
            ProbeNode(0, text = "商家名称"),
            ProbeNode(0, text = "春天便利店"),
            ProbeNode(0, text = "支付方式"),
            ProbeNode(0, text = "示例卡(0012)"),
            ProbeNode(0, text = "交易时间"),
            ProbeNode(0, text = "2026-12-29 11:31:59"),
            ProbeNode(0, text = "交易单号"),
            ProbeNode(0, text = "DemoOrder-1234567890123456"),
        ))
        assertEquals("success", report["page"])
        assertEquals(12, report["total"])
        assertEquals(11, report["readable"])
        assertEquals(1, report["empty"])
        assertEquals(1, report["withId"])
        assertEquals(true, report["web"])
        assertEquals(false, report["merged"])
        for (field in listOf("status", "paid", "merchant", "channel", "time", "order")) {
            assertEquals(field, 1, counts(report)[field])
        }
        assertEquals(mapOf(
            "field" to "paid", "node" to 3, "parent" to 0, "source" to "desc",
            "id" to true, "kind" to "text", "via" to "adjacent",
        ), hits(report).single { it["field"] == "paid" })
        for (secret in listOf("private", "支付成功", "208.01", "春天", "0012", "2026", "DemoOrder", "123456")) {
            assertFalse(report.toString().contains(secret))
        }
    }

    @Test fun mergedCardDoesNotConfuseDiscountPriceBalanceAndPaid() {
        val report = sample(
            "账单详情", "交易成功",
            "实付金额 ￥28.60\n商品金额 ¥32.60，商家优惠 −¥4.00，余额 190.50 元，" +
                "收款方：小橙子，付款方式：银行借记卡(1234)，支付时间 12月29日 08:23，交易单号 4200******9613",
        )
        assertEquals("detail", report["page"])
        assertEquals(true, report["merged"])
        for (field in listOf("status", "paid", "original", "discount", "balance", "merchant", "channel", "time", "maskedOrder")) {
            assertEquals(field, 1, counts(report)[field])
        }
        assertEquals(0, counts(report)["amount"])
        assertEquals(0, counts(report)["order"])
        assertTrue(hits(report).filter { it["node"] == 2 }.all { it["via"] == "merged" })
    }

    @Test fun duplicateDescriptionsAreNotDistinctCandidatesButDifferentNodesAndAmountsAre() {
        val report = ProbeAnalyzer.analyze(listOf(
            ProbeNode(text = "付款成功", description = "付款成功"),
            ProbeNode(text = "−29.53", description = "¥29.53"),
            ProbeNode(text = "¥29.53"),
            ProbeNode(text = "实付 ¥11.10 或 ¥12.20"),
        ))
        assertEquals(1, counts(report)["status"])
        assertEquals(2, counts(report)["amount"])
        assertEquals(2, counts(report)["paid"])
    }

    @Test fun noLabelsNoSyntheticValueMatchesAndNoUnsafeParentIndex() {
        val report = ProbeAnalyzer.analyze(listOf(
            ProbeNode(parent = 87777123, text = "交易详情"),
            ProbeNode(parent = -233333, text = "支付成功"),
            ProbeNode(text = "20261229080013882233"),
            ProbeNode(text = "2026.12.29"),
            ProbeNode(text = "实付金额"),
            ProbeNode(text = "支付方式"),
            ProbeNode(text = "商户名称"),
            ProbeNode(text = "交易单号"),
            ProbeNode(text = "复制"),
        ))
        assertEquals("detail", report["page"])
        assertEquals(-1, hits(report).single()["parent"])
        assertEquals("status", hits(report).single()["field"])
        assertEquals("unknown", ProbeAnalyzer.analyze(emptyList())["page"])
        assertEquals(0, ProbeAnalyzer.analyze(emptyList())["readable"])
    }

    @Test fun sensitiveOrChatMarkersDiscardTheWholeSampleEvenWhenDetectedLast() {
        val blank = ProbeAnalyzer.analyze(emptyList()) + ("page" to "blocked")
        for (sensitive in listOf(
            ProbeNode(sensitive = true),
            ProbeNode(text = "123456", className = "android.widget.EditText", sensitive = true),
            ProbeNode(text = "输入支付密码"),
            ProbeNode(description = "短信验证码"),
            ProbeNode(description = "切换到按住说话"),
            ProbeNode(text = "聊天信息"),
        )) {
            val probe = ProbeAnalyzer.analyze(listOf(
                ProbeNode(text = "付款成功 ￥55.50", hasId = true, className = "WebView"), sensitive,
            ))
            assertEquals(blank, probe)
        }
        assertFalse(ProbeNode(text = "SECRET123").toString().contains("SECRET"))
    }

    @Test fun hasNoLiveBillingDecisionAndBoundsDiagnostics() {
        for (negative in listOf("付款中", "交易关闭", "支付失败", "未支付成功", "退款成功", "已撤销")) {
            assertEquals(negative, "other", sample("账单详情", negative, "￥41.90")["page"])
        }
        assertEquals("detail", sample("交易详情", "申请退款")["page"])
        val report = sample(*Array(90) { "¥21.11" })
        assertEquals("unknown", report["page"])
        assertEquals(90, counts(report)["amount"])
        assertEquals(48, hits(report).size)
    }

    @Test fun syntheticSeparateAndMergedFixturesCoverBothPageTypesAndNoText() {
        for (detail in listOf(true, false)) {
            val separate = mutableListOf(ProbeNode(className = "android.widget.LinearLayout"))
            fun row(label: String, value: String) {
                val id = separate.size
                separate.add(ProbeNode(0))
                separate.add(ProbeNode(id, text = label))
                separate.add(ProbeNode(id, text = value, hasId = true))
            }
            separate.add(ProbeNode(0, text = if (detail) "账单详情" else "支付成功"))
            if (detail) row("交易状态", "交易成功")
            row("商户名称", "合成纸屋甲")
            row("商品金额", "¥32.60")
            row("商家优惠", "−¥4.00")
            row("实付金额", "¥28.60")
            row("付款方式", "测试卡(6288)")
            row("支付时间", "2026-12-29 10:22:31")
            row("交易单号", "202612291022310000558831")
            val a = ProbeAnalyzer.analyze(separate)
            val b = ProbeAnalyzer.analyze(listOf(ProbeNode(
                description = (if (detail) "账单详情\n交易状态 交易成功" else "支付成功") +
                    "\n实付金额 ￥53.70\n收款方 合成纸屋乙\n付款方式 测试卡(9472)" +
                    "\n付款时间 2026-12-29 11:33:42\n交易单号 202612291133420000997761",
                className = "android.widget.FrameLayout",
                hasId = true,
            )))
            for (report in listOf(a, b)) {
                assertEquals(if (detail) "detail" else "success", report["page"])
                for (field in listOf("status", "paid", "channel", "time", "merchant", "order")) {
                    assertEquals(field, 1, counts(report)[field])
                }
                assertFalse(report.toString().contains("合成纸屋"))
            }
            assertTrue(hits(b).all { it["source"] == "desc" && it["via"] == "merged" && it["kind"] == "group" })
            assertEquals(1, counts(a)["discount"])
            assertEquals(1, counts(a)["original"])
        }
        val empty = ProbeAnalyzer.analyze(listOf(ProbeNode(), ProbeNode(0, className = "android.view.View")))
        assertEquals(2, empty["empty"])
        assertEquals(0, empty["readable"])
        assertEquals("unknown", empty["page"])
    }

    @Test fun negativeAndGroupedAmountsDoNotConfuseCardAndOrderNumbers() {
        for (amount in listOf("−¥1,002.90", "-1,045.20", "￥-1,200.50", "－ 67.00", "− 1,028.05 元")) {
            val report = sample("交易成功", amount, "付款方式", "借记卡(6688)", "交易号", "2026-12-29")
            assertEquals(amount, 1, counts(report)["amount"])
            assertEquals(0, counts(report)["order"])
        }
        assertEquals(0, counts(sample("￥11,22.33"))["amount"])
        assertEquals(0, counts(sample("未支付成功"))["status"])
        val merged = sample("实际支付金额 ￥32.06，商家优惠金额 1.90元，交易单号 2028*89640")
        assertEquals(1, counts(merged)["paid"])
        assertEquals(1, counts(merged)["discount"])
        assertEquals(1, counts(merged)["maskedOrder"])
        assertEquals(0, counts(merged)["order"])
    }

    @Test fun methodAndOptionalMemoAreNotPasswordOrBalanceScreen() {
        val report = ProbeAnalyzer.analyze(listOf(
            ProbeNode(text = "付款码支付成功"),
            ProbeNode(text = "支付方式：余额宝"),
            ProbeNode(text = "¥30.50", description = "实付金额"),
            ProbeNode(text = "¥42.30"),
            ProbeNode(description = "查看账单详情"),
            ProbeNode(className = "android.widget.EditText", text = "商户名称：我填写的备注"),
        ))
        assertEquals("success", report["page"])
        assertEquals(1, counts(report)["channel"])
        assertEquals(0, counts(report)["balance"])
        assertEquals(1, counts(report)["paid"])
        assertEquals(1, counts(report)["amount"])
        assertEquals(0, counts(report)["merchant"])
        assertEquals(1, counts(sample("付款方式", "余额"))["channel"])
    }
}
