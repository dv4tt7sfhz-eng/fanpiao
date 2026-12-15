package com.benwo.benwo

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONObject

/**
 * 拦截页：一步步变严。
 * 第1级：只提醒；第2级：等10秒；第3级：写下理由 + 等10秒；第4级：锁住，只给去处（紧急情况写理由、等30秒，放行2分钟）。
 * 不管哪一级，最显眼的都是「去处」：回到今天的任务、留白1分钟、读10分钟、找人聊聊。
 */
class InterceptActivity : Activity() {
    companion object {
        @Volatile var showing = false
        private val allowMinutes = intArrayOf(0, 15, 10, 5, 2)

        fun start(ctx: Context, pkg: String, level: Int, kind: String) {
            ctx.startActivity(
                Intent(ctx, InterceptActivity::class.java)
                    .putExtra("pkg", pkg).putExtra("level", level).putExtra("kind", kind)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
            )
        }
    }

    private val h = Handler(Looper.getMainLooper())
    private var pkg = ""
    private var level = 1
    private var kind = "open"
    private var wait = 0
    private var goBtn: Button? = null
    private var reason: EditText? = null
    private val red = Color.parseColor("#FF4A1C")
    private val ink = Color.parseColor("#111111")
    private val mute = Color.parseColor("#5B5552")

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        showing = true
        load(intent)
    }

    override fun onNewIntent(i: Intent) {
        super.onNewIntent(i)
        setIntent(i)
        load(i)
    }

    override fun onDestroy() {
        showing = false
        h.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    @Deprecated("返回键 = 回到桌面，不回到被拦的 App")
    override fun onBackPressed() = goHome()

    private fun load(i: Intent) {
        pkg = i.getStringExtra("pkg") ?: ""
        level = i.getIntExtra("level", 1).coerceIn(1, 4)
        kind = i.getStringExtra("kind") ?: "open"
        wait = if (level >= 4) 30 else if (level >= 2) 10 else 0
        h.removeCallbacksAndMessages(null)
        build()
        if (wait > 0) countdown()
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun text(s: String, size: Float, color: Int = ink, bold: Boolean = false, top: Int = 8) = TextView(this).apply {
        text = s
        textSize = size
        setTextColor(color)
        if (bold) typeface = Typeface.DEFAULT_BOLD
        setLineSpacing(0f, 1.25f)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(top) }
    }

    private fun button(s: String, primary: Boolean, onClick: () -> Unit) = Button(this).apply {
        text = s
        textSize = 17f
        isAllCaps = false
        setTextColor(if (primary) Color.WHITE else ink)
        background = GradientDrawable().apply {
            cornerRadius = dp(12).toFloat()
            if (primary) setColor(red) else { setColor(Color.TRANSPARENT); setStroke(dp(2), ink) }
        }
        minHeight = dp(52)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) }
        setOnClickListener { onClick() }
    }

    private fun build() {
        val st = GuardStore(this)
        val label = st.label(pkg)
        val goal = st.goal()
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(24), dp(48), dp(24), dp(32))
        }
        val title = when {
            kind == "adult" -> "这里可能有成人内容"
            level >= 4 -> "这一阵先锁住了"
            else -> "等一下"
        }
        col.addView(text(title, 32f, red, true, 0))
        col.addView(text(if (kind == "adult") "「$label」里识别到了成人内容。" else "你正要打开「$label」· 第${level}级", 16f, mute))
        val week = goal.optString("week")
        val next = goal.optString("nextTask")
        if (week.isNotEmpty()) col.addView(text("这周的目标：$week", 16f, ink, false, 16))
        if (next.isNotEmpty()) col.addView(text("下一个任务：$next", 16f, ink))
        val advice = st.lastAdvice()
        if (advice.isNotEmpty()) col.addView(text("AI 的建议：$advice", 15f, mute))

        col.addView(text("换一个去处", 20f, ink, true, 24))
        col.addView(button("回到今天的任务", true) { openApp("today") })
        col.addView(button("去留白1分钟", false) { openApp("blank") })
        col.addView(button("读10分钟", false) { openApp("read") })
        col.addView(text("或者给一个朋友发条消息，约他聊聊天、见个面。", 15f, mute, false, 12))

        col.addView(text("还是要用", 20f, ink, true, 28))
        if (level >= 3) {
            reason = EditText(this).apply {
                hint = "写下为什么现在要用（至少4个字）"
                textSize = 16f
                layoutParams = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) }
                addTextChangedListener(object : TextWatcher {
                    override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                    override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                    override fun afterTextChanged(s: Editable?) = refreshGo()
                })
            }
            col.addView(reason)
        } else reason = null
        goBtn = button("", false) { go() }
        col.addView(goBtn)
        col.addView(text("返回键 = 回到桌面。", 13f, mute, false, 16).apply { gravity = Gravity.CENTER })
        refreshGo()

        setContentView(ScrollView(this).apply {
            setBackgroundColor(Color.WHITE)
            isFillViewport = true
            addView(col)
        })
    }

    private fun countdown() {
        h.postDelayed(object : Runnable {
            override fun run() {
                wait--
                refreshGo()
                if (wait > 0) h.postDelayed(this, 1000L)
            }
        }, 1000L)
    }

    private fun canGo() = wait <= 0 && (level < 3 || (reason?.text?.toString()?.trim()?.length ?: 0) >= 4)

    private fun refreshGo() {
        val b = goBtn ?: return
        val m = allowMinutes[level]
        b.text = when {
            wait > 0 -> "再等 $wait 秒"
            level >= 4 -> "紧急使用 $m 分钟"
            else -> "继续使用 $m 分钟"
        }
        b.isEnabled = canGo()
        b.alpha = if (b.isEnabled) 1f else 0.45f
        b.visibility = View.VISIBLE
    }

    private fun go() {
        if (!canGo()) return
        val st = GuardStore(this)
        val m = allowMinutes[level]
        st.allow(pkg, m)
        st.addEvent(JSONObject().put("p", pkg).put("label", st.label(pkg)).put("kind", "pass").put("level", level)
            .put("reason", reason?.text?.toString()?.trim() ?: ""))
        finish()
    }

    private fun openApp(route: String) {
        startActivity(
            Intent(this, MainActivity::class.java).putExtra("route", route)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
        finish()
    }

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }
}
