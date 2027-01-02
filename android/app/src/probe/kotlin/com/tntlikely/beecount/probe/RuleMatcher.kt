package com.tntlikely.beecount.probe

/** Only typed fields leave the matcher. Eligibility still depends on the ledger's
 * freshness, ownership, duplicate, account and user-preference checks. */
internal object RuleMatcher {
    fun capture(
        nodes: List<ProbeNode>,
        app: String,
        now: Long,
        allowGeneric: Boolean = false,
    ): Map<String, Any>? {
        val receipt = ReceiptParser.parse(
            nodes,
            app,
            allowInferredDetail = true,
            allowGeneric = allowGeneric,
        ) ?: return null
        return captureReceipt(receipt, app, now)
    }

    fun captureReceipt(receipt: Receipt, app: String, now: Long): Map<String, Any>? {
        if (receipt.app != app) return null
        if (receipt.fields.none { it.field == "amount" } || receipt.amountError.isNotEmpty()) return null
        val order = receipt.fields.firstOrNull { it.orderHash.isNotEmpty() }?.orderHash
        // Reopening a receipt (including a later recapture) must not count as a second trial.
        val sample = order ?: ruleDigest("sample", app,
            receipt.fields.map { it.field + ":" + it.value }.sorted().joinToString("\u0000"))
        return buildMap {
            put("app", app)
            put("page", receipt.page)
            put("capturedAt", now)
            put("sampleHash", sample)
            if (receipt.inferredDetail) put("inferredDetail", true)
            if (receipt.pageAnchors.isNotEmpty()) put("pageAnchors", receipt.pageAnchors)
            put("candidates", receipt.fields.map { field ->
                buildMap<String, Any> {
                    put("field", field.field)
                    put("selector", field.selector)
                    put("label", field.label)
                    put("value", field.value)
                    if (field.paid) put("paid", true)
                }
            })
        }
    }

    /** Picker results may only bind one unambiguous, typed element per field. */
    fun validPick(receipt: Receipt, picked: Map<String, String>): Boolean {
        if ("amount" !in picked || (receipt.inferredDetail && "time" !in picked)) return false
        return picked.all { (name, selector) ->
            val field = receipt.fields.singleOrNull { it.field == name && it.selector == selector } ?: return@all false
            field.bounds != null
        }
    }

    fun match(
        nodes: List<ProbeNode>,
        app: String,
        rules: List<Map<String, Any>>,
        now: Long,
    ): Map<String, Any>? {
        val enabled = rules.filter { it["enabled"] == true && it["app"] == app }
        if (enabled.isEmpty()) return null
        val (customRules, structuredRules) = enabled.partition { it["page"] == "custom" }
        if (structuredRules.isNotEmpty()) {
            val allowInferred = structuredRules.any { it["page"] == "detail" && it["inferredDetail"] == true }
            val receipt = ReceiptParser.parse(nodes, app, allowInferredDetail = allowInferred)
            if (receipt != null) {
                val matched = matchReceipt(receipt, app, structuredRules, now)
                if (matched != null) return matched
            }
        }
        if (customRules.isNotEmpty()) {
            val receipt = ReceiptParser.parseGeneric(nodes, app) ?: return null
            return matchReceipt(receipt, app, customRules, now)
        }
        return null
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
            if (receipt.page == "custom") {
                val anchors = (rule["pageAnchors"] as? List<*>)?.mapNotNull { it as? String }?.filter { it.isNotBlank() }.orEmpty()
                if (anchors.isNotEmpty() && receipt.screenTexts.isNotEmpty() &&
                    anchors.none { anchor -> receipt.screenTexts.any { it.contains(anchor, ignoreCase = true) } }) {
                    return@filter false
                }
            } else {
                if ((rule["inferredDetail"] == true) != receipt.inferredDetail) return@filter false
                if (receipt.inferredDetail && (receipt.bound(rule, "amount").size != 1 ||
                        receipt.bound(rule, "time").singleOrNull()?.instant?.let { it > 0 } != true)) {
                    return@filter false
                }
            }
            // Binding a wallet category is optional. Once selected it is a
            // condition, independent of the user's local expense category ID.
            val expected = rule["receiptCategory"].toStringOrEmpty()
            if (expected.isNotEmpty() || (rule["fields"] as? Map<*, *>)?.containsKey("category") == true) {
                if (expected.isBlank() || receipt.bound(rule, "category").singleOrNull()?.value != expected) {
                    return@filter false
                }
            }
            val keyword = rule["keyword"].toStringOrEmpty().trim()
            if (keyword.isEmpty()) return@filter true
            val merchant = receipt.bound(rule, "merchant").singleOrNull()
            if (merchant != null) merchant.value.contains(keyword, ignoreCase = true)
            else receipt.page == "custom" && receipt.screenTexts.any { it.contains(keyword, ignoreCase = true) }
        }
        if (matching.isEmpty()) return null
        val specific = matching.filter { it["keyword"].toStringOrEmpty().isNotBlank() }
        val scoped = specific.ifEmpty { matching }
        // A page can have separate mappings for several bank cards. Use only
        // the explicitly paired channel value at its saved element. Ties still
        // conflict, and an unknown card cannot select an arbitrary mapping.
        val (mapped, fallback) = scoped.partition { it.hasChannelMapping() }
        val paired = mapped.filter { rule ->
            val actual = receipt.bound(rule, "channel").singleOrNull()?.value
            actual != null && channelKey(actual) == channelKey(rule["channel"])
        }
        val candidates = paired.ifEmpty { fallback }.ifEmpty { scoped }
        val applicable = candidates.filter { it["receiptCategory"].toStringOrEmpty().isNotEmpty() }
            .ifEmpty { candidates }

        val rule = applicable.first()
        val fields = rule["fields"] as? Map<*, *> ?: emptyMap<Any, Any>()
        val amounts = receipt.fields.filter { it.field == "amount" }
        val paid = amounts.filter { it.paid }
        val selected = receipt.bound(rule, "amount")
        val amount = selected.singleOrNull()
        val merchant = receipt.bound(rule, "merchant").singleOrNull()
        val note = receipt.bound(rule, "note").singleOrNull()
        val channel = receipt.bound(rule, "channel").singleOrNull()
        val time = receipt.bound(rule, "time").singleOrNull()
        val order = receipt.bound(rule, "order").singleOrNull()

        val isCustom = receipt.page == "custom"
        // Ambiguous or moved amount slots cannot even be presented as payable drafts.
        val error = when {
            applicable.size > 1 -> "conflict"
            !isCustom && receipt.amountError.isNotEmpty() -> receipt.amountError
            amounts.isEmpty() -> "amount"
            selected.size > 1 || (!isCustom && (paid.size > 1 || (paid.isEmpty() && amounts.size > 1))) -> "ambiguous"
            !isCustom && receipt.fields.map { it.orderHash }.filter { it.isNotEmpty() }.distinct().size > 1 -> "ambiguous"
            amount == null || amount.cents <= 0 -> "changed"
            !isCustom && paid.isNotEmpty() && !amount.paid -> "amount"
            else -> ""
        }
        val reason = when {
            error.isNotEmpty() -> error
            isCustom -> ""
            receipt.inferredDetail || !receipt.success -> "history"
            amount == null || !amount.explicitCurrency -> "currency"
            !amount.paid && amount.label !in setOf("支付金额", "付款金额", "交易金额") -> "amount"
            listOf("channel", "time", "order", "merchant").any {
                fields[it].toStringOrEmpty().isNotBlank() && receipt.bound(rule, it).size != 1
            } -> "changed"
            time == null || time.instant <= 0 -> "missingTime"
            order == null || order.orderHash.isEmpty() -> "missingOrder"
            channel == null || channel.label.isEmpty() || channelKey(channel.value) != channelKey(rule["channel"]) ||
                rule["defaultAccount"] == true -> "channel"
            else -> ""
        }
        val valid = error.isEmpty()
        return mapOf(
            "ruleId" to rule.getValue("id"), "app" to app, "page" to receipt.page,
            "amountCents" to if (valid) amount?.cents ?: 0L else 0L,
            "merchant" to if (valid) merchant?.value.orEmpty() else "",
            "note" to if (valid) note?.value.orEmpty() else "",
            "channel" to if (valid) channel?.value.orEmpty() else "",
            "occurredAt" to if (valid) time?.instant ?: 0L else 0L,
            "orderHash" to if (valid) order?.orderHash.orEmpty() else "",
            "safe" to reason.isEmpty(), "reason" to reason, "capturedAt" to now,
        )
    }

    private fun Any?.toStringOrEmpty() = this as? String ?: ""

    // Keep this in sync with page_rule_mapping.dart and the editor. Names
    // and the bank card suffix are significant. Only typography is ignored.
    private fun channelKey(value: Any?) = value.toStringOrEmpty()
        .filterNot { it.isWhitespace() }.replace('（', '(').replace('）', ')').lowercase()

    private fun Map<String, Any>.hasChannelMapping() =
        this["defaultAccount"] != true && ((this["accountId"] as? Number)?.toLong() ?: 0) != 0L &&
            (this["fields"] as? Map<*, *>)?.get("channel").toStringOrEmpty().isNotBlank() &&
            channelKey(this["channel"]).isNotEmpty()

    private fun Receipt.bound(rule: Map<String, Any>, field: String): List<ReceiptField> {
        val selector = (rule["fields"] as? Map<*, *>)?.get(field) as? String ?: return emptyList()
        return fields.filter { it.field == field && it.selector == selector }
    }
}
