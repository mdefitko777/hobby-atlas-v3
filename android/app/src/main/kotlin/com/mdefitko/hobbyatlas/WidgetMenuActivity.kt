package com.mdefitko.hobbyatlas

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.GridLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.max
import kotlin.math.min

// 1×1 위젯을 누르면 바탕 화면 위에 뜨는 선택 창 — 앱을 켜지 않고 (Flutter 없이) 바로 뜬다.
// 위젯 바로 아래(자리가 없으면 위)에 위젯과 같은 유리 판 하나: 고른 기능마다 색 바탕 아이콘 + 이름. 밖을 누르거나 뒤로 가면 닫힌다.
// 기능을 누르면 그때 앱을 그 화면으로 연다 (HaWidget.openIntent 와 같은 hobbyatlas://open/<기능>).
class WidgetMenuActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 뒤 바탕 화면을 흐리게 (Android 12+, 기기가 창 흐림을 켜 둔 때만) — 유리 판 글자가 뒤 위젯과 겹쳐 보이지 않게
        val blur = Build.VERSION.SDK_INT >= 31 && getSystemService(WindowManager::class.java).isCrossWindowBlurEnabled
        if (blur) {
            window.addFlags(WindowManager.LayoutParams.FLAG_BLUR_BEHIND)
            window.attributes = window.attributes.apply { blurBehindRadius = (28 * resources.displayMetrics.density).toInt() }
        }
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val group = intent.getStringExtra("group") ?: "mz"
        val tools = WidgetStore.tools(this, id, group).mapNotNull { WidgetTools.byId[it] }
        val dp = resources.displayMetrics.density
        fun px(v: Int) = (v * dp).toInt()
        // 위젯과 같은 어두운 유리 (2026-12-23 주인: 1×1 을 눌러 뜨는 창도 같은 반투명 판) — 밤 · 낮 같다
        val glass = 0x552C303C
        val edge = 0x46FFFFFF
        val ink = 0xFFF4F4F8.toInt()

        val root = FrameLayout(this).apply {
            setBackgroundColor(if (blur) 0x33000000 else 0x80000000.toInt()) // 바탕 화면을 살짝만 어둡게 — 유리 판이 바탕 화면 위에 뜬 것처럼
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
                setColor(glass)
                setStroke(dp.toInt().coerceAtLeast(1), edge)
            }
            isClickable = true // 판 안의 빈 곳을 눌러도 닫히지 않게
            visibility = View.INVISIBLE // 자리를 정한 뒤 보인다
        }
        for (tool in tools) {
            val light = WidgetTools.light(tool.group)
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
                    setColor((light and 0x00FFFFFF) or 0x2E000000) // 묶음 색을 옅게 깐 칸
                }
            }
            tile.addView(
                ImageView(this).apply {
                    setImageResource(tool.icon)
                    setColorFilter(light)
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
        if (tool == "mz-qr") {
            startActivity(QrPopupActivity.intent(this)) // 앱을 켜지 않고 QR 만
            close()
            return
        }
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
}
