package com.mdefitko.hobbyatlas

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.res.Configuration
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.GridLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.max
import kotlin.math.min

// 1×1 위젯을 누르면 바탕 화면 위에 뜨는 선택 창 — 앱을 켜지 않고 (Flutter 없이) 바로 뜬다.
// 위젯 바로 아래(자리가 없으면 위)에 흰 판 하나: 고른 기능마다 색 바탕 아이콘 + 이름. 밖을 누르거나 뒤로 가면 닫힌다.
// 기능을 누르면 그때 앱을 그 화면으로 연다 (HaWidget.openIntent 와 같은 hobbyatlas://open/<기능>).
class WidgetMenuActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val group = intent.getStringExtra("group") ?: "mz"
        val tools = WidgetStore.tools(this, id, group).mapNotNull { WidgetTools.byId[it] }
        val dp = resources.displayMetrics.density
        fun px(v: Int) = (v * dp).toInt()
        val night = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        val base = if (night) 0xFF1F2024.toInt() else 0xFFFFFFFF.toInt()
        val ink = if (night) 0xFFEDEDF0.toInt() else 0xFF1E1E28.toInt()

        val root = FrameLayout(this).apply {
            setBackgroundColor(0x66000000)
            setOnClickListener { close() }
        }
        val cols = when {
            tools.size == 4 -> 4
            tools.size > 9 -> 4
            else -> min(max(tools.size, 1), 3)
        }
        val card = GridLayout(this).apply {
            columnCount = cols
            setPadding(px(12), px(14), px(12), px(10))
            background = GradientDrawable().apply {
                cornerRadius = 24 * dp
                setColor(base)
            }
            elevation = 8 * dp
            isClickable = true // 판 안의 빈 곳을 눌러도 닫히지 않게
            visibility = View.INVISIBLE // 자리를 정한 뒤 보인다
        }
        for (tool in tools) {
            val strong = WidgetTools.strong(tool.group)
            val cell = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                setPadding(px(4), px(4), px(4), px(6))
                contentDescription = WidgetStore.label(this@WidgetMenuActivity, tool.id)
                setOnClickListener { open(tool.id) }
            }
            val tile = FrameLayout(this).apply {
                background = GradientDrawable().apply {
                    cornerRadius = 18 * dp
                    setColor(blend(strong, base, if (night) 0.24f else 0.12f))
                }
            }
            tile.addView(
                ImageView(this).apply {
                    setImageResource(tool.icon)
                    setColorFilter(if (night) WidgetTools.light(tool.group) else strong)
                },
                FrameLayout.LayoutParams(px(30), px(30), Gravity.CENTER),
            )
            cell.addView(tile, LinearLayout.LayoutParams(px(60), px(60)))
            cell.addView(
                TextView(this).apply {
                    text = WidgetStore.label(this@WidgetMenuActivity, tool.id)
                    textSize = 13f
                    setTextColor(ink)
                    gravity = Gravity.CENTER
                    maxLines = 1
                    ellipsize = TextUtils.TruncateAt.END
                },
                LinearLayout.LayoutParams(px(80), ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = px(6) },
            )
            card.addView(cell)
        }
        root.addView(card, FrameLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        setContentView(root)

        // 위젯 자리(sourceBounds, 화면 좌표) 바로 아래 — 자리가 모자라면 위, 그것도 없으면 가운데
        val src = intent.sourceBounds
        card.post {
            val at = IntArray(2).also { root.getLocationOnScreen(it) }
            val gap = px(10)
            val edge = px(12)
            val w = card.width
            val h = card.height
            if (src == null) {
                card.x = ((root.width - w) / 2).toFloat()
                card.y = ((root.height - h) / 2).toFloat()
            } else {
                val x = (src.left - at[0]).coerceIn(edge, max(edge, root.width - w - edge))
                var y = src.bottom - at[1] + gap
                if (y + h > root.height - edge) y = src.top - at[1] - gap - h
                card.x = x.toFloat()
                card.y = y.coerceIn(edge, max(edge, root.height - h - edge)).toFloat()
            }
            card.visibility = View.VISIBLE
        }
    }

    override fun onStop() {
        super.onStop()
        if (!isFinishing) finish() // 홈 버튼 등으로 떠나면 남겨 두지 않는다
    }

    private fun open(tool: String) {
        startActivity(
            Intent(this, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("hobbyatlas://open/$tool")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
        )
        close()
    }

    private fun close() {
        finish()
        @Suppress("DEPRECATION")
        overridePendingTransition(0, 0)
    }

    /** a 를 t 만큼 b 위에 섞은 색 (불투명) */
    private fun blend(a: Int, b: Int, t: Float): Int {
        fun ch(shift: Int) = (((a shr shift) and 0xFF) * t + ((b shr shift) and 0xFF) * (1 - t)).toInt() and 0xFF
        return (0xFF shl 24) or (ch(16) shl 16) or (ch(8) shl 8) or ch(0)
    }
}
