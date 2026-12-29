package com.tntlikely.beecount.probe

/** Only typed fields leave the matcher. Eligibility still depends on the ledger's
 * freshness, ownership, duplicate, account and user-preference checks. */
internal object RuleMatcher {
    fun capture(nodes: List<ProbeNode>, app: String, now: Long): Map<String, Any>? {
        val receipt = ReceiptParser.parse(nodes, app) ?: return null
        return captureReceipt(receipt, app, now)
    }

    fun captureReceipt(receipt: Receipt, app: String, now: Long): Map<String, Any>? {
        if (receipt.app != app) return null
        if (receipt.fields.none { it.field == "amount" } || receipt.amountError.isNotEmpty()) return null
        val order = receipt.fields.firstOrNull { it.orderHash.isNotEmpty() }?.orderHash
        // Reopening a receipt (including a later recapture) must not count as a second trial.
        val sample = order ?: ruleDigest("sample", app,
            receipt.fields.map { it.field + ":" + it.value }.sorted().joinToString("\u0000"))
        return mapOf(
            "app" to app, "page" to receipt.page, "capturedAt" to now, "sampleHash" to sample,
            "candidates" to receipt.fields.map {
                mapOf("field" to it.field, "selector" to it.selector, "label" to it.label, "value" to it.value)
            },
        )
    }

    fun match(
        nodes: List<ProbeNode>,
        app: String,
        rules: List<Map<String, Any>>,
        now: Long,
    ): Map<String, Any>? {
        if (rules.none { it["enabled"] == true && it["app"] == app }) return null
        val receipt = ReceiptParser.parse(nodes, app) ?: return null
        return matchReceipt(receipt, app, rules, now)
    }

    fun matchReceipt(
        receipt: Receipt,
        app: String,
        rules: List<Map<String, Any>>,
        now: Long,
    ): Map<String, Any>? {
        if (receipt.app != app) return null
        val enabled = rules.filter { it["app"] == app && it["enabled"] == true && it["id"].toStringOrEmpty().isNotBlank() }
        if (enabled.isEmpty()) return null
        val matching = enabled.filter { it["page"] == receipt.page }.filter { rule ->
            val keyword = rule["keyword"].toStringOrEmpty().trim()
            if (keyword.isEmpty()) return@filter true
            val merchant = receipt.bound(rule, "merchant").singleOrNull()
            merchant != null && merchant.value.contains(keyword, ignoreCase = true)
        }
        if (matching.isEmpty()) return null
        val specific = matching.filter { it["keyword"].toStringOrEmpty().isNotBlank() }
        val applicable = specific.ifEmpty { matching }

        val rule = applicable.first()
        val fields = rule["fields"] as? Map<*, *> ?: emptyMap<Any, Any>()
        val amounts = receipt.fields.filter { it.field == "amount" }
        val paid = amounts.filter { it.paid }
        val selected = receipt.bound(rule, "amount")
        val amount = selected.singleOrNull()
        val merchant = receipt.bound(rule, "merchant").singleOrNull()
        val channel = receipt.bound(rule, "channel").singleOrNull()
        val time = receipt.bound(rule, "time").singleOrNull()
        val order = receipt.bound(rule, "order").singleOrNull()

        // Ambiguous or moved amount slots cannot even be presented as payable drafts.
        val error = when {
            applicable.size > 1 -> "conflict"
            receipt.amountError.isNotEmpty() -> receipt.amountError
            amounts.isEmpty() -> "amount"
            selected.size > 1 || paid.size > 1 || (paid.isEmpty() && amounts.size > 1) -> "ambiguous"
            receipt.fields.map { it.orderHash }.filter { it.isNotEmpty() }.distinct().size > 1 -> "ambiguous"
            amount == null -> "changed"
            paid.isNotEmpty() && !amount.paid -> "amount"
            else -> ""
        }
        val reason = when {
            error.isNotEmpty() -> error
            !receipt.success -> "history"
            amount == null || !amount.explicitCurrency -> "currency"
            !amount.paid && amount.label !in setOf("支付金额", "付款金额", "交易金额") -> "amount"
            listOf("channel", "time", "order", "merchant").any {
                fields[it].toStringOrEmpty().isNotBlank() && receipt.bound(rule, it).size != 1
            } -> "changed"
            time == null || time.instant <= 0 -> "missingTime"
            order == null || order.orderHash.isEmpty() -> "missingOrder"
            channel == null || channel.value != rule["channel"] -> "channel"
            else -> ""
        }
        val valid = error.isEmpty()
        return mapOf(
            "ruleId" to rule.getValue("id"), "app" to app, "page" to receipt.page,
            "amountCents" to if (valid) amount?.cents ?: 0L else 0L,
            "merchant" to if (valid) merchant?.value.orEmpty() else "",
            "channel" to if (valid) channel?.value.orEmpty() else "",
            "occurredAt" to if (valid) time?.instant ?: 0L else 0L,
            "orderHash" to if (valid) order?.orderHash.orEmpty() else "",
            "safe" to reason.isEmpty(), "reason" to reason, "capturedAt" to now,
        )
    }

    private fun Any?.toStringOrEmpty() = this as? String ?: ""

    private fun Receipt.bound(rule: Map<String, Any>, field: String): List<ReceiptField> {
        val selector = (rule["fields"] as? Map<*, *>)?.get(field) as? String ?: return emptyList()
        return fields.filter { it.field == field && it.selector == selector }
    }
}
