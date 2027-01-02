package com.tntlikely.beecount.probe

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.text.InputFilter
import android.view.*
import android.view.inputmethod.InputMethodManager
import android.widget.*
import com.tntlikely.beecount.R
import org.json.JSONObject
import kotlin.math.min

/** A single, temporary review card. No clicks in the payment app and no focus
 * request until the user explicitly chooses to edit the note. */
internal object RulePopup {
    private var close: (() -> Unit)? = null
    private var current: String? = null
    private val main = Handler(Looper.getMainLooper())
    private var identity: List<String>? = null
    private val keys = listOf("app","page","ruleId","orderHash","amountCents","merchant","channel","occurredAt")

    fun checkMatch(match: RuleData) {
        val shown = identity ?: return
        if (shown != keys.map { match[it].toString() }) dismiss()
    }
    fun dismiss(id: String? = null) { if (id == null || id == current) close?.invoke() }

    fun show(request: JSONObject, item: JSONObject): Boolean {
        val c = PageProbeService.connected as? PageRulesService ?: return false
        if (!c.showingReceipt(request.optString("app"))) return false
        // Preserve the card the user is editing. Further results go to notifications.
        if (close != null) return false
        return runCatching {
            build(c, item, request.getString("app"))
            identity = keys.map { request.optString(it) }
            true
        }.getOrElse { dismiss(); false }
    }

    private fun build(c: PageRulesService, item: JSONObject, app: String) {
        val ui = c.appLocalized()
        val id = item.getString("taskId")
        val wm = c.getSystemService(WindowManager::class.java)
        val screen = c.resources.displayMetrics
        fun dp(value: Int) = (value * screen.density).toInt()
        val ink = Color.rgb(22, 51, 58)
        val white = Color.WHITE
        val soft = Color.rgb(239, 244, 245)
        val yellow = Color.rgb(255, 207, 37)
        fun bg(color: Int, r: Int = 12) = GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(r).toFloat()
        }
        fun label(text: String, size: Int = 15) = TextView(c).apply {
            this.text = text
            textSize = size.toFloat()
            setTextColor(ink)
            maxLines = 2
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), dp(5), dp(6), dp(5))
        }
        fun button(text: String, highlight: Boolean = false, tap: () -> Unit) =
            label(text).apply {
                background = bg(if (highlight) yellow else soft)
                gravity = Gravity.CENTER
                minHeight = dp(46)
                setOnClickListener { tap() }
            }
        val panel = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(16))
            background = bg(white, 20)
        }
        val window = ScrollView(c).apply {
            addView(panel)
            isFillViewport = false
            clipToOutline = true
            background = bg(white, 20)
        }
        val params = WindowManager.LayoutParams(
            min(screen.widthPixels - dp(32), dp(386)), WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_SECURE, PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(34)
            title = ui.getString(R.string.rule_tile)
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        }
        val timeout = Runnable { dismiss(id) }
        fun visible() = c.showingReceipt(app, params.flags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE == 0)
        val checkWindow = object : Runnable {
            override fun run() {
                if (current != id) return
                // Check only the foreground package while the review card is open.
                if (!runCatching { visible() }.getOrDefault(false)) dismiss(id)
                else main.postDelayed(this, 450)
            }
        }
        fun reset() { main.removeCallbacks(timeout); main.postDelayed(timeout, 60000) }
        val quick = item.optBoolean("canConfirm")
        val title = if (quick) R.string.rule_pending else R.string.rule_review
        panel.addView(label(ui.getString(R.string.rule_tile) + "   ·   " + ui.getString(title), 14))
        panel.addView(label(RuleAlerts.amount(item), 26).apply { setTypeface(null, Typeface.BOLD) })
        panel.addView(label(RuleAlerts.summary(item)))
        val choices = item.optJSONObject("choices")
        val edits = mutableMapOf<String, Any>()
        val section = LinearLayout(c).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
        val actions = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL }
        fun addAction(res: Int, highlight: Boolean, tap: () -> Unit) {
            actions.addView(button(ui.getString(res), highlight, tap),
                LinearLayout.LayoutParams(0, -2, 1f).apply { setMargins(dp(2),dp(9),dp(2),0) })
        }
        var note: EditText? = null
        if (quick && choices != null) {
            fun pick(res: Int, field: String, key: String) {
                val options = choices.getJSONArray(field)
                val list = LinearLayout(c).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
                val row = label("").apply {
                    minHeight = dp(45)
                    setOnClickListener {
                        reset()
                        list.visibility = if (list.visibility == View.GONE) View.VISIBLE else View.GONE
                    }
                }
                for (i in 0 until options.length()) {
                    val option = options.getJSONObject(i)
                    fun select() {
                        row.text = ui.getString(res) + "     " + option.getString("name") + "   ⌄"
                        edits[key] = option.getLong("id")
                        list.visibility = View.GONE
                    }
                    if (option.getLong("id") == choices.getLong(key)) select()
                    list.addView(button(option.getString("name")) { reset(); select() })
                }
                section.addView(row)
                section.addView(list)
            }
            pick(R.string.rule_category, "categories", "categoryId")
            pick(R.string.rule_account, "accounts", "accountId")
            note = EditText(c).apply {
                setTextColor(ink)
                setHintTextColor(Color.GRAY)
                hint = ui.getString(R.string.rule_note)
                filters = arrayOf(InputFilter.LengthFilter(256))
                setSingleLine()
                textSize = 15f
                setText(choices.optString("note"))
                setOnClickListener {
                    reset()
                    params.flags = params.flags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE.inv()
                    wm.updateViewLayout(window, params)
                    requestFocus()
                    post { c.getSystemService(InputMethodManager::class.java).showSoftInput(this, 0) }
                }
            }
            section.addView(note)
            addAction(R.string.rule_edit, false) {
                reset()
                section.visibility = if (section.visibility == View.GONE) View.VISIBLE else View.GONE
            }
        }
        addAction(R.string.rule_later, false) { dismiss(id) }
        if (quick) {
            addAction(R.string.rule_confirm, true) {
                if (current != id || RuleAlerts.protected(c) || !visible()) { dismiss(id); return@addAction }
                val data = mutableMapOf<String, Any>("op" to "confirm", "taskId" to id)
                if (note != null && edits.size == 2) {
                    edits["note"] = note.text.toString()
                    data["edits"] = edits
                }
                dismiss(id)
                RuleRunner.submit(c, data)
            }
        } else {
            addAction(R.string.rule_more, true) {
                dismiss(id)
                c.startActivity(RuleAlerts.open(c, id))
            }
        }
        panel.addView(section)
        panel.addView(actions)
        current = id
        close = {
            main.removeCallbacks(timeout)
            main.removeCallbacks(checkWindow)
            identity = null
            close = null
            current = null
            runCatching { wm.removeViewImmediate(window) }
        }
        wm.addView(window, params)
        main.postDelayed(checkWindow, 450)
        reset()
    }
}
