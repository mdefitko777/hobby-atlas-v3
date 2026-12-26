package com.mdefitko.hobbyatlas

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// "hobbyatlas/widgets" 통로 — Flutter 의 lib/home_widgets.dart 가 쓴다 (MainActivity · WidgetConfigActivity 둘 다).
//   configId → 이 화면이 설정하는 위젯 {id, group} (앱 안에서 열었으면 null)
//   list     → 홈 화면에 놓인 위젯 [{id, group, tools}]
//   set      → {id, tools} 저장하고 그 위젯을 다시 그린다
//   labels   → 선택 창에 보일 기능 이름 (앱 언어)
//   canPin · pin → 앱에서 바로 홈 화면에 놓기 (런처가 되면)
//   done     → 위젯 설정 화면 닫기
//   toBack   → 앱을 끄지 않고 뒤로 (태그스타 화면에서 뒤로 → 바탕 화면, 앱 안의 화면은 그대로)
//   qrImage  → 위젯 QR 창(QrPopupActivity)에 보일 내 트레이너 ID PNG (null 이면 지운다)
object WidgetChannel {
    fun attach(activity: Activity, engine: FlutterEngine, configId: Int?, onDone: () -> Unit) {
        val c = activity.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, "hobbyatlas/widgets").setMethodCallHandler { call, result ->
            when (call.method) {
                "configId" -> {
                    val id = configId?.takeIf { it != AppWidgetManager.INVALID_APPWIDGET_ID }
                    result.success(id?.let { mapOf("id" to it, "group" to (WidgetStore.groupOf(c, it) ?: "mz"), "tools" to WidgetStore.tools(c, it, WidgetStore.groupOf(c, it) ?: "mz")) })
                }
                "list" -> result.success(WidgetStore.placed(c))
                "set" -> {
                    val id = call.argument<Int>("id")
                    val tools = call.argument<List<String>>("tools")
                    if (id == null || tools.isNullOrEmpty()) {
                        result.success(false)
                    } else {
                        WidgetStore.setTools(c, id, tools)
                        HaWidget.refresh(c, id)
                        result.success(true)
                    }
                }
                "labels" -> {
                    val labels = call.arguments as? Map<*, *>
                    if (labels != null) {
                        WidgetStore.setLabels(c, labels.entries.associate { (k, v) -> k.toString() to v.toString() })
                        for (w in WidgetStore.placed(c)) HaWidget.refresh(c, w["id"] as Int) // 읽어 주는 이름도 새 언어로
                    }
                    result.success(null)
                }
                "canPin" -> result.success(
                    Build.VERSION.SDK_INT >= 26 && AppWidgetManager.getInstance(c).isRequestPinAppWidgetSupported,
                )
                "pin" -> {
                    val cls = WidgetStore.providers[call.argument<String>("group")]
                    if (cls == null || Build.VERSION.SDK_INT < 26) {
                        result.success(false)
                    } else {
                        result.success(AppWidgetManager.getInstance(c).requestPinAppWidget(ComponentName(c, cls), null, null))
                    }
                }
                "toBack" -> {
                    activity.moveTaskToBack(true)
                    result.success(null)
                }
                "qrTickets" -> {
                    try {
                        val m = call.arguments as? Map<*, *>
                        QrPopupActivity.writeTickets(c, m?.get("tickets") as? List<*> ?: emptyList<Any>(), m?.get("account")?.toString())
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "qrImage" -> {
                    val f = QrPopupActivity.file(c)
                    val bytes = call.arguments as? ByteArray
                    try {
                        if (bytes == null) f.delete() else f.writeBytes(bytes)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "done" -> {
                    result.success(null)
                    onDone()
                }
                else -> result.notImplemented()
            }
        }
    }
}
