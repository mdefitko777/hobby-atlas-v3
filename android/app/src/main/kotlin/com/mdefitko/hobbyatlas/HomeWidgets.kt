package com.mdefitko.hobbyatlas

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import kotlin.math.min

// 홈 화면 위젯 — 메자스타 · 베이블레이드 X · 카메라 묶음마다 하나. 놓은 뒤 끌어서 1×1 · 2×1 · 3×1 · 4×1 · 2×2 … 아무 크기로.
// 2026-12-23 주인:
//   - 어두운 유리(2번 밝기) 판 하나에 아이콘만 (글자 없음). 1×1 이 아니면 아이콘이 몇 개든 끊기지 않은 한 판.
//   - 크기가 작아도 고른 기능은 다 보인다 — 칸 수에 맞춰 줄 수를 고른다 ([WidgetGrid]).
//   - 보일 기능은 사람마다 고른다 (놓을 때 · 위젯 길게 누르기 › 설정 · 앱 서랍 › 위젯). 다른 묶음 기능도 섞을 수 있다.
//   - 1×1 은 누르면 고른 기능들이 바탕 화면 위에 뜬다 (WidgetMenuActivity). 하나만 골랐으면 그것을 바로 연다.
// 누르면 hobbyatlas://open/<기능> 으로 MainActivity 를 연다 → "hobbyatlas/share" 통로로 Flutter 에 {type: open, target} →
// lib/share/share_intake.dart (SharedOpen) → 앱 셸이 그 화면을 연다 (lib/screens/s_app_shell.dart _openTarget).
// 기능 목록 · 순서는 Flutter 의 lib/home_widgets.dart 와 같아야 한다.

/** 위젯에 놓을 수 있는 기능 — id 는 _openTarget 의 곳 이름 */
object WidgetTools {
    data class Tool(val id: String, val group: String, val icon: Int, val ko: String)

    val all = listOf(
        Tool("mz-battle", "mz", R.drawable.wg_bolt, "배틀 추천"),
        Tool("mz-camera", "mz", R.drawable.wg_camera, "카메라"),
        Tool("mz-rank", "mz", R.drawable.wg_rank, "순위"),
        Tool("mz-log", "mz", R.drawable.wg_log, "배틀 기록"),
        Tool("mz-stats", "mz", R.drawable.wg_stats, "통계"),
        Tool("mz-qr", "mz", R.drawable.wg_qr, "QR"),
        Tool("bb-combo", "bb", R.drawable.wg_bey, "조합"),
        Tool("bb-saved", "bb", R.drawable.wg_saved, "저장"),
        Tool("bb-deck", "bb", R.drawable.wg_deck, "덱"),
        Tool("bb-log", "bb", R.drawable.wg_log, "배틀 기록"),
        Tool("bb-stats", "bb", R.drawable.wg_stats, "통계"),
        Tool("bb-camera", "bb", R.drawable.wg_camera, "카메라"),
        Tool("cam-camera", "cam", R.drawable.wg_camera, "카메라"),
        Tool("cam-barcode", "cam", R.drawable.wg_barcode, "바코드"),
        Tool("cam-album", "cam", R.drawable.wg_album, "앨범"),
        Tool("search", "cam", R.drawable.wg_search, "검색"),
    )
    val byId = all.associateBy { it.id }

    fun defaults(group: String) = all.filter { it.group == group }.map { it.id }

    fun groupIcon(group: String) = when (group) {
        "mz" -> R.drawable.wg_tag
        "bb" -> R.drawable.wg_bey
        else -> R.drawable.wg_camera
    }

    /** 유리 판 위 아이콘 색 (옅게) */
    fun light(group: String) = when (group) {
        "mz" -> 0xFFFF9A80.toInt()
        "bb" -> 0xFFC6B0FF.toInt()
        else -> 0xFF8CCCFF.toInt()
    }

    /** 흰 판 위 아이콘 색 (선택 창) — 앱의 채널 색 */
    fun strong(group: String) = when (group) {
        "mz" -> 0xFFE3350D.toInt()
        "bb" -> 0xFF6C3CC4.toInt()
        else -> 0xFF1C86D9.toInt()
    }
}

/** 위젯마다 고른 기능 (기기 파일 하나) · 선택 창 이름(앱 언어 — Flutter 가 넣어 둔다) */
object WidgetStore {
    private fun prefs(c: Context) = c.getSharedPreferences("ha_widgets", Context.MODE_PRIVATE)

    val providers = mapOf(
        "mz" to MezastarWidget::class.java,
        "bb" to BeyWidget::class.java,
        "cam" to CameraWidget::class.java,
    )

    fun tools(c: Context, id: Int, group: String): List<String> {
        val saved = prefs(c).getString("w_$id", null) ?: return WidgetTools.defaults(group)
        return saved.split(',').filter { WidgetTools.byId.containsKey(it) }.ifEmpty { WidgetTools.defaults(group) }
    }

    fun setTools(c: Context, id: Int, tools: List<String>) {
        prefs(c).edit().putString("w_$id", tools.filter { WidgetTools.byId.containsKey(it) }.joinToString(",")).apply()
    }

    fun forget(c: Context, id: Int) = prefs(c).edit().remove("w_$id").apply()

    fun label(c: Context, tool: String): String =
        prefs(c).getString("label_$tool", null) ?: WidgetTools.byId[tool]?.ko ?: tool

    fun setLabels(c: Context, labels: Map<String, String>) {
        val e = prefs(c).edit()
        for ((k, v) in labels) e.putString("label_$k", v)
        e.apply()
    }

    fun groupOf(c: Context, id: Int): String? {
        val cls = AppWidgetManager.getInstance(c).getAppWidgetInfo(id)?.provider?.className ?: return null
        return providers.entries.firstOrNull { it.value.name == cls }?.key
    }

    /** 홈 화면에 놓인 위젯 — [{id, group, tools}] */
    fun placed(c: Context): List<Map<String, Any>> {
        val m = AppWidgetManager.getInstance(c)
        return providers.flatMap { (group, cls) ->
            m.getAppWidgetIds(ComponentName(c, cls)).map { id ->
                mapOf("id" to id, "group" to group, "tools" to tools(c, id, group))
            }
        }
    }
}

/** 몇 줄 × 몇 칸 — 아이콘이 가장 커지는 쪽 (같으면 줄이 적은 쪽). Flutter 미리 보기도 같은 셈 (lib/home_widgets.dart widgetGrid) */
object WidgetGrid {
    fun of(n: Int, w: Float, h: Float): Pair<Int, Int> {
        if (n <= 1) return 1 to 1
        var best = 1 to n
        var bestSize = -1f
        for (rows in 1..n) {
            val cols = (n + rows - 1) / rows
            if ((rows - 1) * cols >= n) continue // 빈 줄이 생기는 나눔은 건너뛴다
            val size = min(w / cols, h / rows)
            if (size > bestSize + 0.5f) {
                bestSize = size
                best = rows to cols
            }
        }
        return best
    }
}

abstract class HaWidget : AppWidgetProvider() {
    protected abstract val group: String

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) render(context, manager, id, group)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        render(context, manager, id, group) // 크기를 바꿨다
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        for (id in ids) WidgetStore.forget(context, id)
    }

    companion object {
        /** 1×1 로 보는 크기 (dp) — 2×1 은 어느 홈 화면에서도 이보다 넓다 */
        private const val ONE_CELL = 110f

        fun refresh(c: Context, id: Int) {
            val group = WidgetStore.groupOf(c, id) ?: return
            render(c, AppWidgetManager.getInstance(c), id, group)
        }

        fun render(c: Context, m: AppWidgetManager, id: Int, group: String) {
            val opts = m.getAppWidgetOptions(id)
            // 안드로이드 12+: 놓인 크기들(가로 · 세로 화면, 폴드 안 · 밖)마다 따로 그려 둔다
            val views = if (Build.VERSION.SDK_INT >= 31) {
                @Suppress("DEPRECATION")
                val sizes = opts.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                if (!sizes.isNullOrEmpty()) {
                    RemoteViews(sizes.take(16).associateWith { build(c, id, group, it.width, it.height) })
                } else {
                    fallback(c, id, group, opts)
                }
            } else {
                fallback(c, id, group, opts)
            }
            m.updateAppWidget(id, views)
        }

        private fun fallback(c: Context, id: Int, group: String, opts: Bundle): RemoteViews {
            val w = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 250
            val h = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 60
            return build(c, id, group, w.toFloat(), h.toFloat())
        }

        private fun build(c: Context, id: Int, group: String, w: Float, h: Float): RemoteViews {
            val tools = WidgetStore.tools(c, id, group)
            if (w < ONE_CELL && h < ONE_CELL) {
                val v = RemoteViews(c.packageName, R.layout.widget_single)
                val only = tools.singleOrNull()?.let { WidgetTools.byId[it] }
                v.setImageViewResource(R.id.single_icon, only?.icon ?: WidgetTools.groupIcon(group))
                v.setInt(R.id.single_icon, "setColorFilter", WidgetTools.light(only?.group ?: group))
                v.setContentDescription(R.id.single_icon, only?.let { WidgetStore.label(c, it.id) })
                v.setOnClickPendingIntent(
                    R.id.widget_root,
                    if (only != null) openIntent(c, id, only.id) else menuIntent(c, id, group),
                )
                return v
            }
            val (rows, cols) = WidgetGrid.of(tools.size, w - 12f, h - 12f)
            val v = RemoteViews(c.packageName, R.layout.widget_panel)
            v.removeAllViews(R.id.widget_rows)
            for (r in 0 until rows) {
                val row = RemoteViews(c.packageName, R.layout.widget_row)
                for (col in 0 until cols) {
                    val slot = RemoteViews(c.packageName, R.layout.widget_slot)
                    val tool = tools.getOrNull(r * cols + col)?.let { WidgetTools.byId[it] }
                    if (tool == null) {
                        slot.setViewVisibility(R.id.slot, View.INVISIBLE) // 마지막 줄 빈칸 — 위 줄과 칸을 맞춘다
                    } else {
                        slot.setImageViewResource(R.id.slot_icon, tool.icon)
                        slot.setInt(R.id.slot_icon, "setColorFilter", WidgetTools.light(tool.group))
                        slot.setContentDescription(R.id.slot, WidgetStore.label(c, tool.id))
                        slot.setOnClickPendingIntent(R.id.slot, openIntent(c, id, tool.id))
                    }
                    row.addView(R.id.widget_row, slot)
                }
                v.addView(R.id.widget_rows, row)
            }
            return v
        }

        fun openIntent(c: Context, id: Int, tool: String): PendingIntent {
            // QR 은 앱을 켜지 않고 바탕 화면 위에 바로 (QrPopupActivity) — 앱 안의 배틀 추천은 그대로 (2026-12-26 주인)
            val intent = if (tool == "mz-qr") QrPopupActivity.intent(c) else Intent(c, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("hobbyatlas://open/$tool")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            // 위젯 · 기능마다 다른 요청 번호 — 같으면 마지막 것 하나로 합쳐진다
            return PendingIntent.getActivity(
                c,
                id * 31 + tool.hashCode(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun menuIntent(c: Context, id: Int, group: String): PendingIntent {
            val intent = Intent(c, WidgetMenuActivity::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                putExtra("group", group)
                data = Uri.parse("hobbyatlas://menu/$id") // 위젯마다 다른 intent
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            }
            // 바꿀 수 있는(MUTABLE) intent 라야 홈 화면이 위젯 자리(sourceBounds)를 채워 준다 — 창을 위젯 바로 아래에 띄우려고.
            // 받는 곳이 정해진(명시) intent 라 다른 앱이 가로챌 수 없다
            val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            return PendingIntent.getActivity(c, id * 31 + 7, intent, PendingIntent.FLAG_UPDATE_CURRENT or mutable)
        }
    }
}

class MezastarWidget : HaWidget() {
    override val group = "mz"
}

class BeyWidget : HaWidget() {
    override val group = "bb"
}

class CameraWidget : HaWidget() {
    override val group = "cam"
}
