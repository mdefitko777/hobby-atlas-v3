package com.mdefitko.hobbyatlas

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

// 홈 화면 위젯 — 메자스타 · 베이블레이드 X · 카메라, 묶음마다 2×1(아이콘 넷) · 1×1(아이콘 하나).
// 2026-12-23 주인: 앱을 열고 찾아 들어가지 않고 홈 화면에서 바로 쓰게. 글자 없이 아이콘만.
// 누르면 hobbyatlas://open/<곳> 으로 MainActivity 를 연다 → "hobbyatlas/share" 통로로 Flutter 에 {type: open, target} →
// lib/share/share_intake.dart (SharedOpen) → 앱 셸이 그 화면을 연다 (lib/screens/s_app_shell.dart _openTarget).
// 1×1 은 그 묶음의 도구 줄(시트)을 연다. 위젯은 그림이 바뀌지 않아 updatePeriodMillis = 0 (갱신 없음).


/** 공통: 놓일 때 · 다시 그릴 때 아이콘과 누를 곳을 채운다 */
abstract class HomeWidget : AppWidgetProvider() {
    protected abstract val layout: Int
    protected abstract val icons: List<Pair<Int, String>>

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val slots = listOf(R.id.icon1, R.id.icon2, R.id.icon3, R.id.icon4)
        for (id in ids) {
            val views = RemoteViews(context.packageName, layout)
            icons.forEachIndexed { i, (drawable, target) ->
                val slot = slots[i]
                views.setImageViewResource(slot, drawable)
                views.setOnClickPendingIntent(slot, openIntent(context, target))
            }
            // 1×1 은 판 전체가 누를 곳
            if (icons.size == 1) views.setOnClickPendingIntent(R.id.widget_root, openIntent(context, icons[0].second))
            manager.updateAppWidget(id, views)
        }
    }

    private fun openIntent(context: Context, target: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse("hobbyatlas://open/$target")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        // 곳마다 다른 요청 번호 — 같으면 마지막 것 하나로 합쳐진다
        return PendingIntent.getActivity(
            context,
            target.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}

class MezastarFourWidget : HomeWidget() {
    override val layout = R.layout.widget_four
    override val icons = listOf(
        R.drawable.wg_mz_battle to "mz-battle",
        R.drawable.wg_mz_camera to "mz-camera",
        R.drawable.wg_mz_qr to "mz-qr",
        R.drawable.wg_mz_log to "mz-log",
    )
}

class MezastarOneWidget : HomeWidget() {
    override val layout = R.layout.widget_one
    override val icons = listOf(R.drawable.wg_mz_tag to "mz")
}

class BeyFourWidget : HomeWidget() {
    override val layout = R.layout.widget_four
    override val icons = listOf(
        R.drawable.wg_bb_combo to "bb-combo",
        R.drawable.wg_bb_saved to "bb-saved",
        R.drawable.wg_bb_camera to "bb-camera",
        R.drawable.wg_bb_log to "bb-log",
    )
}

class BeyOneWidget : HomeWidget() {
    override val layout = R.layout.widget_one
    override val icons = listOf(R.drawable.wg_bb_combo to "bb")
}

class CameraFourWidget : HomeWidget() {
    override val layout = R.layout.widget_four
    override val icons = listOf(
        R.drawable.wg_cam_camera to "cam-camera",
        R.drawable.wg_cam_barcode to "cam-barcode",
        R.drawable.wg_cam_album to "cam-album",
        R.drawable.wg_cam_search to "search",
    )
}

class CameraOneWidget : HomeWidget() {
    override val layout = R.layout.widget_one
    override val icons = listOf(R.drawable.wg_cam_camera to "cam")
}
