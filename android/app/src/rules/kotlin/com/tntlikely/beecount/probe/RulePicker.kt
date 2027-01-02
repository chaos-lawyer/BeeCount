package com.tntlikely.beecount.probe

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.tntlikely.beecount.R
import kotlin.math.roundToInt

/** An in-memory picker over one fixed sample. It never reads or interacts with the underlying window. */
internal class RulePicker(private val service: PageRulesService) {
    private val wm get() = service.getSystemService(WindowManager::class.java)
    private var window: PickerWindow? = null
    val showing get() = window != null

    private val names = linkedMapOf(
        "amount" to R.string.picker_amount, "merchant" to R.string.picker_merchant,
        "note" to R.string.picker_note, "channel" to R.string.picker_channel,
        "category" to R.string.picker_category, "time" to R.string.picker_time,
        "order" to R.string.picker_order,
    )

    private class Target(val field: String, val selector: String, val preview: String, val areas: List<Rect>)

    fun show(
        receipt: Receipt,
        bounds: Map<String, List<Rect>>,
        onDone: (Map<String, String>) -> Unit,
        onCancel: () -> Unit,
    ): Boolean {
        if (showing || !service.rulesConsented || service.screenLocked()) return false
        val required = if (receipt.inferredDetail) setOf("amount", "time") else setOf("amount")
        val targets = receipt.fields.groupBy { it.field }.mapValues { (_, entries) ->
            entries.groupBy { it.selector }.mapNotNull { (selector, items) ->
                val entry = items.firstOrNull() ?: return@mapNotNull null
                if (selector.isBlank() || entry.field !in names) return@mapNotNull null
                val areas = bounds[selector].orEmpty().filterNot { it.isEmpty }.distinct().map { Rect(it) }
                if (areas.isEmpty()) return@mapNotNull null
                Target(entry.field, selector, entry.value, areas)
            }
        }.filterValues { it.isNotEmpty() }
        if (!targets.keys.containsAll(required)) return false
        return runCatching {
            val ui = service.appLocalized()
            val picker = PickerWindow(ui, targets, required, onDone, onCancel)
            val params = WindowManager.LayoutParams(
                MATCH_PARENT, MATCH_PARENT, WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_SECURE or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT,
            ).apply {
                title = ui.getString(R.string.picker_title)
                if (Build.VERSION.SDK_INT >= 30) {
                    setFitInsetsTypes(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                }
            }
            window = picker
            wm.addView(picker, params)
            true
        }.getOrElse { dismiss(); false }
    }

    fun dismiss() {
        val picker = window ?: return
        window = null
        runCatching { wm.removeViewImmediate(picker) }
    }

    private inner class PickerWindow(
        private val ui: Context,
        private val targets: Map<String, List<Target>>,
        private val required: Set<String>,
        private val onDone: (Map<String, String>) -> Unit,
        private val onCancel: () -> Unit,
    ) : FrameLayout(ui) {
        private val selected = mutableMapOf<String, Target>()
        private var active = "amount"
        private var atTop = false
        private val config = resources.configuration
        private val compact = config.screenWidthDp >= 500 && config.screenHeightDp < 500
        private val dark = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        private val ink = if (dark) 0xfff1f5f6.toInt() else 0xff16333a.toInt()
        private val muted = if (dark) 0xffb6c2ca.toInt() else 0xff536970.toInt()
        private val surface = if (dark) 0xff20282e.toInt() else Color.WHITE
        private val soft = if (dark) 0xff303c43.toInt() else 0xfff0f4f5.toInt()
        private val accent = 0xffffcf25.toInt()
        private val darkInk = 0xff16333a.toInt()
        private val picked = if (dark) 0xff86e1c9.toInt() else 0xff00715c.toInt()
        private val markers = Highlights()
        private val hint = label(12).apply {
            gravity = Gravity.START or Gravity.CENTER_VERTICAL
            maxLines = 2
            setTextColor(muted)
            accessibilityLiveRegion = ACCESSIBILITY_LIVE_REGION_POLITE
        }
        private val strip = HorizontalScrollView(ui).apply {
            isFillViewport = true
            isHorizontalScrollBarEnabled = true
            isScrollbarFadingEnabled = false
        }
        private val buttons = names.mapValues { (key, name) -> FieldButton(key, name) }
        private val cancel = action(R.string.picker_cancel) { finish(false) }
        private val done = action(R.string.picker_done) { finish(true) }
        private val clear = action(R.string.picker_clear) { selected.remove(active); refresh() }
        private val move = action(R.string.picker_move_up) { moveCard() }

        // Either edge must leave the other half of the sample accessible. Oversized text can scroll.
        private val card = object : ScrollView(ui) {
            override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
                val w = minOf(MeasureSpec.getSize(widthMeasureSpec), dp(560))
                val h = MeasureSpec.getSize(heightMeasureSpec) / 2
                super.onMeasure(MeasureSpec.makeMeasureSpec(w, MeasureSpec.EXACTLY),
                    MeasureSpec.makeMeasureSpec(h, MeasureSpec.AT_MOST))
            }
        }

        init {
            isMotionEventSplittingEnabled = false
            isClickable = true
            addView(markers, MATCH_PARENT, MATCH_PARENT)
            val content = column().apply {
                setPadding(dp(8), dp(6), dp(8), dp(8))
                isClickable = true
            }
            val title = label(16, bold = true).apply {
                setText(R.string.picker_title)
                gravity = Gravity.START or Gravity.CENTER_VERTICAL
            }
            val scrollHint = label(11).apply {
                setText(R.string.picker_scroll)
                setPadding(dp(6), 0, 0, 0)
                setTextColor(muted)
                visibility = GONE
            }
            val heading = column().apply {
                setPadding(dp(4), 0, dp(4), 0)
                addView(row().apply { addView(title); addView(scrollHint) })
                addView(caption(if ("time" in required) R.string.picker_receipt_time else R.string.picker_receipt))
            }
            content.addView(row().apply {
                addView(heading, weighted())
                if (compact) { addView(clear); addView(move) }
                addView(cancel)
                addView(done)
            })
            strip.addView(row().apply {
                setPadding(0, dp(4), 0, dp(4))
                for (button in buttons.values) {
                    addView(button, LinearLayout.LayoutParams(button.minimumWidth, WRAP_CONTENT, 1f).apply {
                        setMargins(dp(1), 0, dp(1), 0)
                    })
                }
            })
            strip.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
                val overflow = strip.canScrollHorizontally(1) || strip.canScrollHorizontally(-1)
                scrollHint.visibility = if (overflow) VISIBLE else GONE
            }
            content.addView(strip, MATCH_PARENT, WRAP_CONTENT)
            if (!compact) content.addView(row().apply {
                setPadding(dp(6), 0, 0, 0)
                addView(hint, weighted())
                addView(clear)
                addView(move)
            })
            // Wallet labels are optional selectors. The ledger, expense category and account
            // are local choices in the editor, never tap targets on the payment page.
            content.addView(View(ui).apply { setBackgroundColor(soft) }, MATCH_PARENT, dp(1))
            content.addView(LinearLayout(ui).apply {
                orientation = if (compact) LinearLayout.HORIZONTAL else LinearLayout.VERTICAL
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(4), dp(5), dp(4), 0)
                val localTitle = caption(R.string.picker_local, bold = true)
                val fields = caption(R.string.picker_local_fields)
                if (compact) {
                    localTitle.setPadding(0, 0, dp(8), 0)
                    addView(localTitle, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
                    addView(fields, LinearLayout.LayoutParams(0, WRAP_CONTENT, 2.4f))
                } else {
                    addView(localTitle)
                    addView(fields)
                }
            })
            card.apply {
                background = rounded(surface, 20)
                clipToOutline = true
                elevation = dp(10).toFloat()
                isClickable = true
                isVerticalScrollBarEnabled = true
                isScrollbarFadingEnabled = false
                addView(content)
            }
            addView(card, LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
                setMargins(dp(8), dp(8), dp(8), dp(8))
            })
            refresh()
        }

        private fun moveCard() {
            atTop = !atTop
            card.layoutParams = (card.layoutParams as LayoutParams).apply {
                gravity = Gravity.CENTER_HORIZONTAL or (if (atTop) Gravity.TOP else Gravity.BOTTOM)
            }
            move.setText(if (atTop) R.string.picker_move_down else R.string.picker_move_up)
        }

        private fun finish(save: Boolean) {
            if (window !== this || (save && !selected.keys.containsAll(required))) return
            dismiss()
            if (save) onDone(selected.mapValues { it.value.selector }) else onCancel()
        }

        private fun choose(target: Target) {
            if (window !== this || target.field != active) return
            selected[active] = target
            active = required.firstOrNull { it !in selected }
                ?: names.keys.firstOrNull { it in targets && it !in selected } ?: active
            refresh()
        }

        private fun refresh() {
            buttons.values.forEach { it.update() }
            val current = selected[active]
            val field = ui.getString(names.getValue(active))
            hint.text = if (current == null) ui.getString(R.string.picker_hint, field)
                else ui.getString(R.string.picker_selected, field, current.preview)
            clear.visibility = if (current == null) GONE else VISIBLE
            done.isEnabled = selected.keys.containsAll(required)
            done.background = ripple(if (done.isEnabled) accent else soft)
            done.setTextColor(if (done.isEnabled) darkInk else muted)
            markers.display(targets.getValue(active))
            strip.post {
                if (window !== this) return@post
                val button = buttons.getValue(active)
                strip.smoothScrollTo(button.left + (button.width - strip.width) / 2, 0)
            }
        }

        private inner class FieldButton(val field: String, name: Int) : LinearLayout(ui) {
            private val title = label(13, true).apply { setText(name) }
            private val value = label(11)
            init {
                orientation = VERTICAL
                gravity = Gravity.CENTER
                minimumHeight = dp(48)
                minimumWidth = maxOf(dp(48), dp(8) + maxOf(title.paint.measureText(title.text.toString()),
                    value.paint.measureText(ui.getString(R.string.picker_required))).roundToInt())
                setPadding(dp(4), dp(5), dp(4), dp(5))
                addView(title, MATCH_PARENT, WRAP_CONTENT)
                addView(value, MATCH_PARENT, WRAP_CONTENT)
                setOnClickListener { active = field; refresh() }
                isEnabled = field in targets
            }
            fun update() {
                val choice = selected[field]
                isSelected = field == active
                alpha = if (isEnabled) 1f else 0.58f
                background = ripple(if (isSelected) accent else soft)
                title.setTextColor(if (isSelected) darkInk else ink)
                value.setTextColor(when {
                    isSelected -> darkInk
                    choice != null -> picked
                    else -> muted
                })
                // Keep the clock rather than the year visible in the narrow chip.
                value.text = when {
                    choice != null && field == "time" -> choice.preview.substringAfterLast(' ')
                    choice != null -> choice.preview
                    !isEnabled -> ui.getString(R.string.picker_unavailable)
                    field in required -> ui.getString(R.string.picker_required)
                    else -> ui.getString(R.string.picker_optional)
                }
                contentDescription = if (choice == null) {
                    ui.getString(R.string.picker_target, title.text, value.text)
                } else ui.getString(R.string.picker_selected, title.text, choice.preview)
            }
        }

        /** Real touch targets, not synthesized gestures. The transparent gaps consume touches too. */
        private inner class Highlights : FrameLayout(ui) {
            private val origin = IntArray(2)
            private val areas = mutableListOf<Rect>()
            init { isClickable = true }

            fun display(entries: List<Target>) {
                removeAllViews()
                areas.clear()
                for (target in entries) {
                    for (rect in target.areas) {
                        if (areas.size == 32) return
                        areas.add(rect)
                        addView(View(ui).apply {
                            tag = target.selector
                            contentDescription = ui.getString(R.string.picker_target,
                                ui.getString(names.getValue(target.field)), target.preview)
                            background = rounded(0x1affc400, 6).apply { setStroke(dp(2), 0xffffac00.toInt()) }
                            setOnClickListener { choose(target) }
                        }, rect.width(), rect.height())
                    }
                }
            }

            override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
                getLocationOnScreen(origin)
                for ((i, rect) in areas.withIndex()) {
                    getChildAt(i).layout(rect.left - origin[0], rect.top - origin[1],
                        rect.right - origin[0], rect.bottom - origin[1])
                }
            }

            override fun onInterceptTouchEvent(event: MotionEvent): Boolean {
                if (event.actionMasked != MotionEvent.ACTION_DOWN) return false
                // An overlapping pair of different candidates is not a unique hit.
                val hits = areas.indices.filter { areas[it].contains(event.rawX.toInt(), event.rawY.toInt()) }
                return hits.map { getChildAt(it).tag }.distinct().size > 1
            }
        }

        private fun dp(n: Int) = (n * resources.displayMetrics.density).roundToInt()
        private fun rounded(color: Int, radius: Int) = GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius).toFloat()
        }
        private fun ripple(color: Int) = RippleDrawable(
            android.content.res.ColorStateList.valueOf(0x2616333a), rounded(color, 12), null)
        private fun column() = LinearLayout(ui).apply { orientation = LinearLayout.VERTICAL }
        private fun row() = LinearLayout(ui).apply { gravity = Gravity.CENTER_VERTICAL }
        private fun weighted() = LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f)
        private fun caption(name: Int, bold: Boolean = false) = label(12, bold).apply {
            setText(name)
            if (!bold) setTextColor(muted)
            gravity = Gravity.START
            maxLines = Integer.MAX_VALUE
            ellipsize = null
        }
        private fun label(sp: Int, bold: Boolean = false) = TextView(ui).apply {
            textSize = sp.toFloat()
            setTextColor(ink)
            if (bold) setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        private fun action(name: Int, click: () -> Unit) = label(14, bold = true).apply {
            setText(name)
            minHeight = dp(44)
            minWidth = dp(54)
            setPadding(dp(9), 0, dp(9), 0)
            background = ripple(Color.TRANSPARENT)
            setOnClickListener { click() }
        }
    }
}
