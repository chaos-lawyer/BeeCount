package com.tntlikely.beecount.probe

import java.math.BigDecimal
import java.security.MessageDigest
import java.time.LocalDateTime
import java.time.ZoneId

/** Ephemeral, typed observations. Neither raw text nor view IDs are selectors. */
internal class ReceiptField(
    val field: String,
    val selector: String,
    val label: String,
    val value: String,
    val cents: Long = 0,
    val instant: Long = 0,
    val orderHash: String = "",
    val explicitCurrency: Boolean = false,
    val paid: Boolean = false,
    val bounds: FieldBounds? = null,
)

internal class Receipt(
    val app: String,
    val page: String,
    val success: Boolean,
    val fields: List<ReceiptField>,
    val amountError: String,
    val inferredDetail: Boolean = false,
    val screenTexts: Set<String> = emptySet(),
    val pageAnchors: List<String> = emptyList(),
)

internal fun ruleDigest(vararg parts: String): String {
    val bytes = MessageDigest.getInstance("SHA-256")
        .digest(parts.joinToString("\u0000").toByteArray(Charsets.UTF_8))
    val hex = "0123456789abcdef"
    return buildString(64) {
        for (byte in bytes) {
            append(hex[(byte.toInt() ushr 4) and 15])
            append(hex[byte.toInt() and 15])
        }
    }
}

/**
 * Deliberately narrower than the P0 diagnostics. A value must occupy an entire typed slot.
 * An original price, refund, discount or balance can never be promoted to a payment.
 */
internal object ReceiptParser {
    private val status = Regex(
        """(?:^|[\s，,：:；;|]|交易状态|支付状态|付款状态)(?:微信|支付宝|付款码)?(?:支付成功|交易成功|付款成功|扣款成功|支付完成|付款完成|已支付|已付款|支付已完成|付款已完成)(?=$|[\s，,：:；;|。！!¥￥−-]|实付|支付金额|交易金额|付款金额)""",
    )
    private val detail = Regex(
        """(?:^|[\s，,：:；;|])(?:交易|账单|帳單|賬單|订单|支付|付款|收支|扣款)(?:详情|詳情|明细)|^支付凭证""",
    )
    private val excluded = Regex(
        "付款二维码|安全码|短信校验|切换至语音|聊天记录|消息列表|按住语音|忘记密码|" +
            "待收款|收款成功|已收款|收入金额|转账|轉帳|还款|還款|提现|充值|红包|紅包|交易取消|" +
            "已撤回|撤销成功|撤銷成功|部分退款|全部退款|退款金额|已退回|已退还|退回成功|" +
            "退款已|退款处理|退款到账|退款完成|退款申请中|冲正|付款异常|(?:支付|交易|扣款|付款)未成功|未付款|已关闭|待确认付款|" +
            "账单列表|账单记录|全部账单|全部交易|交易记录|收支记录|交易列表",
    )
    private val foreign = Regex(
        """[$€£₩₽₹]|港币|港元|美元|日元|日圆|外币|新台币|台幣|新加坡元|韩元|英镑|欧元|(?i)\b(?:USD|HKD|JPY|EUR|GBP|TWD|SGD|KRW|AUD|CAD|MOP)\b""",
    )
    private val labels = mapOf(
        "paid" to "实付金额|实际付款金额|实际支付金额|实际付款|实际支付|实付款|实付|實付金額|實付|实际扣款|实扣金额",
        "amount" to "交易金额|支付金额|付款金额|订单金额|消费金额|金额|金額",
        "merchant" to "商户全称|商家全称|商户名称|商家名称|收款商户|收款商家|交易对方|收款方|收款人|店铺名称|商户|商家|商戶名稱|收款单位",
        "category" to "交易分类|账单分类|消费分类|支出分类|交易分類|帳單分類|消費分類|支出分類|分类|分類",
        "channel" to "支付方式|付款方式|扣款方式|付款渠道|支付渠道|支付工具|付款银行|付款账户|支付账户|支付卡号",
        "time" to "支付时间|付款时间|交易时间|完成时间|扣款时间|支付時間|交易時間",
        "order" to "交易号|交易单号|交易單號|交易流水号|交易编号|交易订单号|支付宝交易号|微信支付单号|支付单号|流水号",
        "localOrder" to "商家订单号|商户订单号|商家单号|商户单号|商户订单编号|商家订单编号|订单编号|订单号|支付订单号",
        "skip" to "原价|原价格|原金额|商品金额|商品原价|商品总价|优惠前金额|优惠金额|总优惠|优惠|共优惠|已优惠|" +
            "商家优惠|商户优惠|商户优惠金额|商家优惠金额|优惠券|折扣|立减|减免|優惠|满减金额|减免金额|折扣金额|" +
            "抵扣金额|立减金额|余额金额|可用余额|账户余额|账户可用余额|剩余余额|零钱余额|余额|餘額|余额宝余额|" +
            "服务费金额|手续费金额|服务费|手续费|积分|创建时间|订单时间|商品说明|商品名称|备注|商户简称|复制",
    ).flatMap { (field, names) -> names.split('|').map { it to field } }.toMap()
    private val marker = Regex(labels.keys.sortedByDescending { it.length }.joinToString("|"))
    // Only use a semantic resource name for an otherwise unlabelled control. Never
    // turn all of the page's short strings into candidate names or descriptions.
    private fun resourceLabel(id: String?): String? = when (id?.substringAfterLast('/')) {
        "merchant", "merchant_name", "payee_name", "shop_name", "seller_name" -> "商户名称"
        "bill_category", "trade_category", "transaction_category" -> "交易分类"
        "pay_channel", "pay_method", "payment_channel", "payment_method" -> "付款方式"
        "pay_time", "paid_time", "payment_time" -> "支付时间"
        "trade_no", "transaction_id", "trade_number" -> "交易单号"
        "paid_amount", "actual_amount", "amount_paid" -> "实付金额"
        else -> null
    }
    private val money = Regex(
        """([-−－]?)\s*(¥|￥|人民币|CNY)?\s*([-−－]?)\s*((?:\d{1,3}(?:,\d{3}){1,3}|\d{1,10})(?:\.\d{1,2})?)\s*(元)?""",
    )
    private val date = Regex(
        """(?:(\d{4})[-./年])?(\d{1,2})[-./月](\d{1,2})日?\s+(\d{1,2})[:：](\d{2})(?:[:：](\d{2}))?""",
    )
    private val orderNumber = Regex("[A-Za-z0-9_-]{8,96}")
    private val dateOnly = Regex("""\d{4}-\d{1,2}-\d{1,2}""")
    private val masked = Regex("""[*＊•●…]|\.{3,}|[xX]{3,}""")
    private val digits = Regex("""\d{6,}""")
    // Some wallet WebViews expose just a bank name, without the payment label.
    // Never offer arbitrary strings or full card numbers as account identifiers.
    private val bank = Regex(
        """(?:[\u4e00-\u9fff]{2,14}银行|(?i:BOC|ICBC|CCB|ABC|CMB|PSBC|BOCOM|CITIC|SPDB|CIB|CMBC|CEB))""" +
            """(?:\s*(?:储蓄卡|借记卡|信用卡|贷记卡))?(?:\s*(?:\(\d{4}\)|（\d{4}）|尾号\s*\d{4}))?""",
    )
    private val invisible = Regex("""[\u200b-\u200f\ufeff]""")
    private val spaces = Regex("""[\t \u00a0\u3000]+""")
    private val notValues = setOf("复制", "详情", "返回", "完成", "查看", "展开", "关闭", "更多", "查看详情", "未知", "其他")
    private fun clean(raw: String?) = raw.orEmpty().replace(invisible, "").replace(spaces, " ").trim()
    private fun String.slot() = trim { it.isWhitespace() || it in ":：,，;；|、" }

    private val anchorHint = Regex(
        """支付成功|付款成功|交易成功|扣款成功|支付完成|付款完成|交易完成|已完成|已支付|已付款|交易详情|账单详情|订单详情|支付凭证|实付|消费"""
    )

    fun parse(
        nodes: List<ProbeNode>,
        app: String,
        allowInferredDetail: Boolean = false,
        allowGeneric: Boolean = false,
        onIssue: (String) -> Unit = {},
    ): Receipt? {
        fun reject(issue: String): Receipt? {
            if (allowGeneric && issue != "blocked") {
                return parseGeneric(nodes, app, onIssue)
            }
            onIssue(issue)
            return null
        }
        if (nodes.isEmpty()) return null
        if (app !in setOf("wechat", "alipay")) {
            return if (allowGeneric) parseGeneric(nodes, app, onIssue) else null
        }
        if (nodes.size > 501) {
            return if (allowGeneric) parseGeneric(nodes, app, onIssue) else reject("truncated")
        }
        var size = 0
        var success = false
        var isDetail = false
        var nonCny = false
        var heading = ""
        for (node in nodes) {
            if (node.sensitive) return reject("blocked")
            for (raw in listOfNotNull(node.text, node.description)) {
                size += raw.length
                if (raw.length > 4096 || size > 32768) return reject("truncated")
                val value = clean(raw)
                if (excluded.containsMatchIn(value)) return reject("unknownPage")
                if (node.className?.endsWith("EditText") == true) continue
                val matched = status.find(value)
                if (matched != null) success = true
                if (detail.containsMatchIn(value)) isDetail = true
                if (foreign.containsMatchIn(value)) nonCny = true
                if (heading.isEmpty() && matched != null) {
                    heading = ruleDigest(matched.value.slot(), node.resourceId.orEmpty(), node.className.orEmpty())
                }
            }
        }
        val inferred = !success && !isDetail
        if (inferred && !allowInferredDetail) return null
        // Run whole-window checks even when the wallet omitted its toolbar in the WebView.
        val diagnostic = ProbeAnalyzer.analyze(nodes)
        when (diagnostic["page"]) {
            "blocked" -> return reject("blocked")
            "success", "detail" -> if (inferred) return reject("unknownPage")
            "unknown" -> if (!inferred || diagnostic["web"] != true) return reject("unknownPage")
            else -> return reject("unknownPage")
        }

        val page = if (isDetail || inferred) "detail" else "success"
        val collector = Collector(app, page, if (inferred) "web-detail-v1" else heading, inferred)
        collector.read(nodes)
        if (collector.fields.size > 48) return reject("truncated")
        if (inferred) {
            // A diagnostic hit can be a substring of a balance, list, or promotion.
            // Require a single typed amount and one timestamp, never the reported
            // count, a manual page label or a numeric node position alone.
            if (nonCny) return reject("currency")
            val counts = diagnostic["counts"] as Map<*, *>
            val prices = (counts["paid"] as Int) + (counts["amount"] as Int)
            val amounts = collector.fields.filter { it.field == "amount" }
            val times = collector.fields.filter { it.field == "time" }
            if (prices > 1 || amounts.size > 1 || times.size > 1) return reject("ambiguous")
            if (prices != 1 || amounts.size != 1 || collector.amountError.isNotEmpty()) return reject("amount")
            if (times.singleOrNull()?.instant?.let { it > 0 } != true) return reject("missingTime")
            if (collector.fields.count { it.field == "merchant" } > 1 ||
                collector.fields.count { it.field == "order" } > 1) return reject("ambiguous")
        }
        val structured = Receipt(app, page, success, collector.fields.sortedByDescending { it.paid },
            if (nonCny) "currency" else collector.amountError, inferred)
        if (allowGeneric && (structured.fields.none { it.field == "amount" } || structured.amountError.isNotEmpty())) {
            return parseGeneric(nodes, app, onIssue)
        }
        return structured
    }

    /** Arbitrary-screen parser: extracts every visible text / amount / time / order
     * element with a stable structural selector so the user can tap any element on
     * any app's payment success page and reuse the same rule automatically. */
    fun parseGeneric(
        nodes: List<ProbeNode>,
        app: String,
        onIssue: (String) -> Unit = {},
    ): Receipt? {
        if (app.isBlank() || nodes.isEmpty()) {
            onIssue("empty")
            return null
        }
        val fields = mutableListOf<ReceiptField>()
        val screenTexts = linkedSetOf<String>()
        val anchors = linkedSetOf<String>()
        val siblingCounts = mutableMapOf<String, Int>()
        val seenSelectors = mutableSetOf<String>()

        fun addUnique(field: ReceiptField) {
            val key = "${field.field}:${field.selector}"
            if (seenSelectors.add(key)) fields.add(field)
        }

        for (node in nodes) {
            if (node.sensitive || node.className?.endsWith("EditText") == true) continue
            val text = clean(node.text)
            val desc = clean(node.description)
            if (text.isEmpty() && desc.isEmpty()) continue
            val parent = nodes.getOrNull(node.parent)
            val shapeKey = "${node.parent}|${node.resourceId.orEmpty()}|${node.className.orEmpty()}"
            val rank = siblingCounts.getOrDefault(shapeKey, 0)
            siblingCounts[shapeKey] = rank + 1
            val nodeShape = ruleDigest(
                "generic-v1", app, node.resourceId.orEmpty(), node.className.orEmpty(),
                parent?.resourceId.orEmpty(), parent?.className.orEmpty(), rank.toString()
            )
            for ((source, raw) in listOf("text" to text, "desc" to desc)) {
                if (raw.isEmpty() || (source == "desc" && raw == text)) continue
                val value = raw.slot()
                if (value.isEmpty()) continue
                if (value.length in 2..36) screenTexts.add(value)
                if (anchors.size < 4 && value.length in 2..24 && anchorHint.containsMatchIn(value)) {
                    anchors.add(value)
                }

                val isTime = date.containsMatchIn(value) || dateOnly.matches(value)
                val isOrder = value.length in 8..96 && orderNumber.matches(value) &&
                    value.any(Char::isDigit) && !dateOnly.matches(value) &&
                    value.takeLast(4).all { it.isLetterOrDigit() }

                // 1. Amount candidate (supports ¥35.00, -35.00, 35.00元, 35.00, 35, $12.50, etc.)
                val moneyMatch = if (!isTime && !isOrder && value.length <= 48) money.find(value) else null
                if (moneyMatch != null) {
                    val parts = moneyMatch.groupValues
                    val numStr = parts[4].replace(",", "")
                    val parsed = runCatching { BigDecimal(numStr).setScale(2) }.getOrNull()
                    if (parsed != null && parsed.signum() > 0 && parsed <= BigDecimal("999999999.99")) {
                        val explicit = parts[2].isNotEmpty() || parts[5].isNotEmpty()
                        addUnique(ReceiptField(
                            field = "amount",
                            selector = ruleDigest("generic-v1", nodeShape, "amount", source),
                            label = "",
                            value = parsed.toPlainString(),
                            cents = parsed.movePointRight(2).longValueExact(),
                            explicitCurrency = explicit,
                            paid = false,
                            bounds = node.bounds,
                        ))
                    }
                }

                // 2. Time candidate
                val dateMatch = date.find(value)
                if (dateMatch != null) {
                    val parts = dateMatch.groupValues
                    val nowYear = java.time.LocalDate.now().year
                    val year = parts[1].toIntOrNull() ?: nowYear
                    val instant = runCatching {
                        LocalDateTime.of(
                            year, parts[2].toInt(), parts[3].toInt(),
                            parts[4].toInt(), parts[5].toInt(), parts[6].toIntOrNull() ?: 0
                        ).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
                    }.getOrDefault(0L)
                    if (instant > 0L) {
                        addUnique(ReceiptField(
                            field = "time",
                            selector = ruleDigest("generic-v1", nodeShape, "time", source),
                            label = "",
                            value = dateMatch.value,
                            instant = instant,
                            bounds = node.bounds,
                        ))
                    }
                }

                // 3. Order candidate
                if (value.length in 8..96 && orderNumber.matches(value) &&
                    value.any(Char::isDigit) && !dateOnly.matches(value) &&
                    value.takeLast(4).all { it.isLetterOrDigit() }) {
                    addUnique(ReceiptField(
                        field = "order",
                        selector = ruleDigest("generic-v1", nodeShape, "order", source),
                        label = "",
                        value = "•••• " + value.takeLast(4),
                        orderHash = ruleDigest("payment", app, value),
                        bounds = node.bounds,
                    ))
                }

                // 4. Any readable text element can be picked as merchant / note / channel / category
                if (value.length in 1..72 && value.any { it.isLetterOrDigit() } &&
                    value.none { it in "\n\r\u0000" }) {
                    for (fieldName in listOf("merchant", "note", "channel", "category")) {
                        addUnique(ReceiptField(
                            field = fieldName,
                            selector = ruleDigest("generic-v1", nodeShape, fieldName, source),
                            label = "",
                            value = value,
                            bounds = node.bounds,
                        ))
                    }
                }
            }
        }

        if (fields.none { it.field == "amount" }) {
            onIssue("amount")
            return null
        }
        return Receipt(
            app = app,
            page = "custom",
            success = true,
            fields = fields,
            amountError = "",
            inferredDetail = false,
            screenTexts = screenTexts,
            pageAnchors = anchors.toList(),
        )
    }

    private class Collector(
        val app: String,
        val page: String,
        val heading: String,
        val inferred: Boolean,
    ) {
        val fields = mutableListOf<ReceiptField>()
        var amountError = ""
        private var nodeShape = ""
        private var bounds: FieldBounds? = null
        private var start = 0
        private var mirrorEnd = 0

        fun read(nodes: List<ProbeNode>) {
            // A WebView may expose one timestamp on both a group and its child.
            // Do not collapse amounts or two independent transaction rows.
            val parentTimes = mutableMapOf<Int, Long>()
            var previous = -1
            var pending: String? = null
            for ((i, node) in nodes.withIndex()) {
                if (node.className?.endsWith("EditText") == true) {
                    pending = null
                    continue
                }
                val text = clean(node.text)
                val desc = clean(node.description)
                if (text.isEmpty() && desc.isEmpty()) continue
                val parent = nodes.getOrNull(node.parent)
                val near = previous >= 0 && (node.parent == nodes[previous].parent ||
                    node.parent == previous || (parent != null && nodes[previous].parent == parent.parent))
                val adjacent = pending.takeIf { near }
                pending = null
                previous = i
                bounds = node.bounds
                nodeShape = ruleDigest(app, page, heading, node.resourceId.orEmpty(),
                    node.className.orEmpty(), parent?.resourceId.orEmpty(), parent?.className.orEmpty())
                start = fields.size
                for ((source, value) in listOf("text" to text, "desc" to desc)) {
                    if (value.isEmpty() || (source == "desc" && value == text)) continue
                    mirrorEnd = fields.size
                    val other = (if (source == "text") desc else text).slot()
                    val label = other.takeIf { labels.containsKey(it) } ?: adjacent
                    // A label in a node's own description may qualify its text and vice versa.
                    val next = scan(value, source, label, resourceLabel(node.resourceId))
                    if (next != null) pending = next
                }
                if (inferred && fields.size > start) {
                    val added = fields.subList(start, fields.size)
                    val time = added.singleOrNull { it.field == "time" }
                    if (time != null && time.instant > 0) {
                        parentTimes[i] = time.instant
                        if (parentTimes[node.parent] == time.instant) added.remove(time)
                    }
                }
                if (pending != null && fields.size > start) {
                    val key = labels[pending]
                    if (fields.subList(start, fields.size).any {
                            it.field == key || (key == "paid" && it.field == "amount")
                        }) pending = null
                }
                if (fields.size > 48) return
            }
            // Prefer labelled payment information. A standalone bank could also
            // be the payee. Never infer a mapping when the page lists two banks.
            val channels = fields.filter { it.field == "channel" }
            if (channels.size > 1) fields.removeAll { it.field == "channel" && it.label.isEmpty() }
        }

        private fun scan(value: String, source: String, pending: String?, resourceLabel: String?): String? {
            val markers = mutableListOf<MatchResult>()
            for (match in marker.findAll(value)) {
                // Do not split a merchant name on an embedded generic "分类".
                if (match.value in setOf("分类", "分類") && match.range.first > 0 &&
                    !value[match.range.first - 1].isWhitespace()) continue
                val before = markers.lastOrNull()
                val preceding = before?.value ?: pending
                if (labels[preceding] == "channel" && match.value in setOf("余额", "餘額") &&
                    value.substring(before?.range?.last?.plus(1) ?: 0, match.range.first).slot().isEmpty()) continue
                markers.add(match)
            }
            val prefix = value.substring(0, markers.firstOrNull()?.range?.first ?: value.length).slot()
            if (prefix.isNotEmpty()) {
                val withoutTitle = status.replaceFirst(prefix, "").slot()
                val idLabel = resourceLabel.takeIf { pending == null && markers.isEmpty() }
                val kind = when {
                    pending != null -> "adjacent"
                    idLabel != null -> "id"
                    else -> "direct"
                }
                for (line in withoutTitle.lineSequence()) collect(line, pending ?: idLabel, source, kind)
            }
            for ((index, match) in markers.withIndex()) {
                val part = value.substring(match.range.last + 1,
                    markers.getOrNull(index + 1)?.range?.first ?: value.length).slot()
                if (part.isEmpty() && index == markers.lastIndex) return match.value
                if (part.isNotEmpty()) collect(part, match.value, source, "merged")
            }
            return null
        }

        private fun collect(part: String, anchor: String?, source: String, via: String) {
            val value = part.slot()
            if (value.isEmpty() || value in notValues) return
            val kind = labels[anchor]
            if (kind == "skip") return
            val label = anchor.orEmpty()
            fun key(field: String) = ruleDigest("receipt-v1", nodeShape, field, label, source, via)
            val candidate = when {
                kind == "order" || kind == "localOrder" -> {
                    val partial = masked.containsMatchIn(value)
                    if (!partial && (!orderNumber.matches(value) || value.none(Char::isDigit) || dateOnly.matches(value))) return
                    if (value.length !in 8..96 || !value.takeLast(4).all { it.isLetterOrDigit() }) return
                    val hash = if (partial || kind == "localOrder") "" else ruleDigest("payment", app, value)
                    ReceiptField("order", key("order"), label, "•••• " + value.takeLast(4), orderHash = hash, bounds = bounds)
                }
                kind == null && bank.matches(value) ->
                    ReceiptField("channel", key("channel"), "", value, bounds = bounds)
                kind == "category" -> {
                    if (value.length > 32 || value.none(Char::isLetter) ||
                        value.any { !it.isLetter() && it !in " ·&/、-（）()" } ||
                        value in setOf("未分类", "未分類", "选择分类", "修改分类")) return
                    ReceiptField(kind, key(kind), label, value, bounds = bounds)
                }
                kind == "merchant" || kind == "channel" -> {
                    if (value.length > 72 || value.none(Char::isLetter) || digits.containsMatchIn(value) ||
                        value.any { it in "\n\r\u0000" } || status.containsMatchIn(value) || detail.containsMatchIn(value)) return
                    ReceiptField(kind, key(kind), label, value, bounds = bounds)
                }
                kind == "time" || (kind == null && date.matches(value)) -> {
                    val parts = date.matchEntire(value)?.groupValues ?: return
                    val instant = runCatching {
                        LocalDateTime.of(parts[1].toInt(), parts[2].toInt(), parts[3].toInt(), parts[4].toInt(),
                            parts[5].toInt(), parts[6].toIntOrNull() ?: 0).atZone(ZoneId.systemDefault())
                            .toInstant().toEpochMilli()
                    }.getOrDefault(0)
                    ReceiptField("time", key("time"), label, value, instant = instant, bounds = bounds)
                }
                else -> {
                    val parts = if (value.length <= 40) money.matchEntire(value)?.groupValues else null
                    if (parts == null || (parts[1].isNotEmpty() && parts[3].isNotEmpty())) {
                        if (kind == "paid") amountError = "amount"
                        return
                    }
                    val explicit = parts[2].isNotEmpty() || parts[5].isNotEmpty()
                    if (!explicit && kind == null && !parts[4].contains('.')) return
                    val amount = BigDecimal(parts[4].replace(",", "")).setScale(2)
                    if (amount.signum() <= 0) {
                        if (kind == "paid") amountError = "amount"
                        return
                    }
                    ReceiptField("amount", key("amount"), label, amount.toPlainString(),
                        cents = amount.movePointRight(2).longValueExact(), explicitCurrency = explicit,
                        paid = kind == "paid", bounds = bounds)
                }
            }
            // Collapse mirrored properties of one control, never repeated slots within one property.
            val existing = (start until mirrorEnd).firstOrNull {
                fields[it].field == candidate.field && fields[it].value == candidate.value &&
                    fields[it].orderHash == candidate.orderHash
            }
            if (existing == null) fields.add(candidate)
            else if (candidate.paid || fields[existing].label.isEmpty()) fields[existing] = candidate
        }
    }
}
