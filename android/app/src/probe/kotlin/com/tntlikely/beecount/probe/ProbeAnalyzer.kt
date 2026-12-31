package com.tntlikely.beecount.probe

/** Screen coordinates never leave the temporary picker or enter a selector/report. */
internal class FieldBounds(val window: Int, val left: Int, val top: Int, val right: Int, val bottom: Int)

/** A single in-memory sample. parent is an earlier index in the same traversal. */
internal data class ProbeNode(
    val parent: Int = -1,
    val text: String? = null,
    val description: String? = null,
    val className: String? = null,
    val hasId: Boolean = false,
    val sensitive: Boolean = false,
    val resourceId: String? = null,
    val bounds: FieldBounds? = null,
) {
    override fun toString() = "ProbeNode(redacted)"
}

/** Only fixed tokens, structural indexes, flags and counts can cross the report boundary. */
internal object ProbeAnalyzer {
    private val fields = listOf(
        "status", "paid", "amount", "original", "discount", "balance",
        "channel", "merchant", "time", "order", "maskedOrder",
    )
    private const val MAX_HITS = 48
    private val blocked = Regex(
        "密码|密碼|验证码|驗證碼|校验码|动态口令|安全验证|身份验证|验证身份|验证指纹|人脸识别|" +
            "^(?:付款码|收款码|支付码)$|登录|登入|按住说话|按住說話|切换到键盘|切换到按住|聊天信息|发送消息|" +
            """(?i)\b(?:password|passcode|verification code|sign in|voice message)\b""",
    )
    private val other = Regex(
        "(?:支付|付款|交易|扣款)(?:失败|失敗|中(?!心)|关闭|取消|已取消|已关闭|处理中|未完成)|" +
            "(?:未|没有)(?:支付|付款|交易)成功|待支付|待付款|等待支付|退款(?:成功|中|完成|详情)|已退款|已全额退款|已撤销",
    )
    private val detail = Regex("(?<!查看)(?<!前往)(?:交易|账单|帳單|賬單|订单|支付|付款|收支|扣款)(?:详情|詳情|明细)|支付凭证")
    private val labels = mapOf(
        "status" to "支付成功|交易成功|付款成功|扣款成功|支付完成|付款完成|已支付|已付款|支付已完成|付款已完成",
        "paid" to "实付金额|实际付款金额|实际支付金额|实际付款|实际支付|实付款|实付|實付金額|實付|实际扣款|实扣金额",
        "amount" to "交易金额|支付金额|付款金额|订单金额|消费金额|金额|金額",
        "original" to "原价|原价格|优惠前金额|商品金额|商品原价|商品总价|原金额",
        "discount" to "商家优惠金额|商户优惠金额|商家优惠|商户优惠|优惠金额|总优惠|共优惠|已优惠|优惠|优惠券|折扣|立减|减免|優惠",
        "balance" to "可用余额|账户余额|账户可用余额|剩余余额|余额|零钱余额|餘額|余额宝余额",
        "channel" to "支付方式|付款方式|扣款方式|付款渠道|支付渠道|支付工具|付款银行|付款账户|支付账户|支付卡号",
        "merchant" to "商户全称|商家全称|商户名称|商家名称|收款商户|收款商家|交易对方|收款方|收款人|店铺名称|商户|商家|商戶名稱|收款单位",
        "time" to "支付时间|付款时间|交易时间|创建时间|完成时间|扣款时间|支付時間|交易時間",
        "order" to "交易号|交易单号|交易單號|交易流水号|交易编号|订单编号|订单号|商家单号|商户单号|" +
            "商户订单号|商家订单号|支付订单号|微信支付单号|支付单号|流水号|商家订单编号|商户订单编号",
    ).flatMap { (key, words) -> words.split('|').map { it to key } }.toMap()
    private val labelPattern = Regex(labels.keys.sortedByDescending { it.length }.joinToString("|"))
    private fun String.trimField() = trim { it.isWhitespace() || it in ":：,，;；|、" }
    private val space = Regex("""[\s\u00a0\u3000]+""")
    private val invisible = Regex("""[\u200b-\u200f\ufeff]""")
    private val timestamp = Regex(
        """(?<!\d)(?:\d{4}[-./年])?\d{1,2}[-./月]\d{1,2}日?\s*\d{1,2}[:：]\d{2}(?:[:：]\d{2})?(?!\d)""",
    )
    private val clock = Regex("""(?:今天|昨天)?\s*\d{1,2}[:：]\d{2}(?:[:：]\d{2})?""")
    private val isoDate = Regex("""\d{4}-\d{1,2}-\d{1,2}""")
    private const val NUMBER = """(?:\d{1,3}(?:,\d{3}){1,4}|\d{1,12})(?:\.\d{1,2})?"""
    private val currency = Regex(
        """(?:[¥￥]\s*[-+−－]?\s*$NUMBER(?![\d.]|,\d)|(?<![\d.,])$NUMBER\s*元)""",
    )
    private val plainAmount = Regex("""[-+−－]?\s*$NUMBER""")
    private val orderToken = Regex("""[A-Za-z0-9_-]{8,96}""")
    private val masked = Regex("""[*＊•●…]|\.{3,}|[xX]{3,}""")
    private val excludedValues = setOf("复制", "详情", "返回", "完成", "展开", "收起", "查看详情", "更多", "关闭")

    private fun clean(s: String?) =
        s.orEmpty().take(4096).replace(invisible, "").replace(space, " ").trim()

    private fun kind(name: String?, hasChildren: Boolean): String = when {
        name?.endsWith("WebView") == true -> "web"
        name?.endsWith("TextView") == true -> "text"
        hasChildren || name?.endsWith("Layout") == true -> "group"
        name == "android.view.View" -> "view"
        else -> "other"
    }

    /** Field names are fixed tokens. A label by itself is never a successful value match. */
    private fun classify(label: String?, raw: String): List<String> {
        val value = raw.trimField()
        if (value.isBlank() || value in excludedValues) return emptyList()
        return when (label) {
            "order" -> {
                val id = value.removeSuffix("复制").trim()
                when {
                    masked.containsMatchIn(id) -> listOf("maskedOrder")
                    orderToken.matches(id) && id.any(Char::isDigit) && !id.matches(isoDate) -> listOf("order")
                    else -> emptyList()
                }
            }
            "merchant", "channel" ->
                if (value.any(Char::isLetter) && !detail.containsMatchIn(value)) listOf(label) else emptyList()
            "time" -> if (timestamp.containsMatchIn(value) || clock.matches(value)) listOf("time") else emptyList()
            else -> {
                val matches = mutableListOf<String>()
                if (label == null && timestamp.containsMatchIn(value)) matches.add("time")
                val amount = label ?: "amount"
                for (ignored in currency.findAll(value)) matches.add(amount)
                if (matches.isEmpty() && plainAmount.matches(value) && (label != null || '.' in value)) {
                    matches.add(amount)
                }
                matches
            }
        }
    }

    private data class Hit(val field: String, val source: String, val via: String)

    private fun scan(
        value: String,
        source: String,
        pending: String?,
        record: (Hit) -> Unit,
    ): String? {
        // 余额 and 余额宝 can name the payment method, distinct from a balance amount.
        val markers = mutableListOf<MatchResult>()
        for (match in labelPattern.findAll(value)) {
            val preceding = markers.lastOrNull()?.let { labels[it.value] } ?: pending
            if (match.value == "余额" && preceding == "channel") {
                val offset = markers.lastOrNull()?.let { it.range.last + 1 } ?: 0
                if (value.substring(offset, match.range.first).trimField().isEmpty()) continue
            }
            markers.add(match)
        }
        val negative = other.containsMatchIn(value)
        val prefix = value.substring(0, markers.firstOrNull()?.range?.first ?: value.length)
        val adjacent = pending?.let { classify(it, prefix) }.orEmpty()
        if (adjacent.isNotEmpty()) {
            adjacent.forEach { record(Hit(it, source, "adjacent")) }
        } else {
            val via = if (markers.isEmpty()) "direct" else "merged"
            classify(null, prefix).forEach { record(Hit(it, source, via)) }
        }
        for ((i, marker) in markers.withIndex()) {
            val label = labels.getValue(marker.value)
            val end = markers.getOrNull(i + 1)?.range?.first ?: value.length
            val part = value.substring(marker.range.last + 1, end)
            if (label == "status") {
                if (!negative) {
                    record(Hit("status", source, if (value == marker.value) "direct" else "merged"))
                }
                classify(null, part).forEach { record(Hit(it, source, "merged")) }
            } else if (i == markers.lastIndex && part.trimField().isEmpty()) {
                return label
            } else {
                classify(label, part).forEach { record(Hit(it, source, "merged")) }
            }
        }
        return null
    }

    fun analyze(nodes: List<ProbeNode>): Map<String, Any> {
        val counts = fields.associateWith { 0 }.toMutableMap()
        val hits = mutableListOf<Map<String, Any>>()
        var readable = 0
        var withId = 0
        var web = false
        var merged = false
        var isDetail = false
        var isOther = false
        var previous = -1
        var pending: String? = null
        fun report(page: String, size: Int) = mapOf<String, Any>(
            "page" to page, "total" to size, "readable" to readable, "empty" to size - readable,
            "withId" to withId, "web" to web, "merged" to merged, "counts" to counts, "hits" to hits,
        )

        val parents = nodes.mapIndexed { i, node -> node.parent.takeIf { it in 0 until i } ?: -1 }
        val groups = parents.toSet()
        // Check the entire sample before computing any diagnostics, including action descriptions.
        if (nodes.any { node ->
                node.sensitive || blocked.containsMatchIn(clean(node.text)) ||
                    blocked.containsMatchIn(clean(node.description))
            }) return report("blocked", 0)

        for ((index, node) in nodes.withIndex()) {
            val type = kind(node.className, index in groups)
            if (type == "web") web = true
            if (node.hasId) withId++
            if (node.className?.endsWith("EditText") == true) continue
            val text = clean(node.text)
            val desc = clean(node.description)
            if (text.isEmpty() && desc.isEmpty()) continue
            readable++
            val parent = parents[index]
            val near = previous >= 0 && (parent == parents[previous] || parent == previous ||
                (parent >= 0 && parents[parent] == parents[previous]))
            val context = if (near) pending else null
            val candidates = mutableListOf<Hit>()
            pending = null
            // A TextView can expose its value through one property and label through the other.
            val textLabel = labels[text.trimField()]
            val descLabel = labels[desc.trimField()]
            for ((source, value) in listOf("text" to text, "desc" to desc)) {
                if (value.isEmpty() || (source == "desc" && value == text)) continue
                if (detail.containsMatchIn(value)) isDetail = true
                if (other.containsMatchIn(value)) isOther = true
                val textFields = candidates.map { it.field }.toSet()
                val paired = (if (source == "text") descLabel else textLabel)?.takeIf { it != "status" }
                val next = scan(value, source, paired ?: context) { hit ->
                    // Android may mirror a visible amount in the content description.
                    if (hit.field !in textFields) {
                        candidates.add(if (paired != null && hit.via == "adjacent") hit.copy(via = "merged") else hit)
                    }
                }
                if (next != null) pending = next
            }
            if (candidates.any { it.field == pending || (pending == "order" && it.field == "maskedOrder") }) {
                pending = null
            }
            previous = index
            for (hit in candidates) {
                if (hit.via == "merged") merged = true
                counts[hit.field] = counts.getValue(hit.field) + 1
                if (hits.size < MAX_HITS) {
                    hits.add(mapOf(
                        "field" to hit.field, "node" to index, "parent" to parent,
                        "source" to hit.source, "id" to node.hasId, "kind" to type, "via" to hit.via,
                    ))
                }
            }
        }
        return report(when {
            isOther -> "other"
            isDetail -> "detail"
            counts.getValue("status") > 0 -> "success"
            else -> "unknown"
        }, nodes.size)
    }
}
