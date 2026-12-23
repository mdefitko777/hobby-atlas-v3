package com.mdefitko.hobbyatlas

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

// 위젯을 놓을 때 · 위젯 길게 누르기 › 설정 에서 열리는 "위젯" 화면 — 앱 서랍 › 위젯 과 같은 Flutter 화면(lib/screens/y_widget_screen.dart).
// 앱 전체가 아니라 그 화면 하나만 띄운다 (lib/main.dart widgetConfigMain): 계정 · 동기화 · 알림은 켜지 않는다.
// 처음부터 "됐다"로 돌려 둔다 — 고르지 않고 뒤로 가도 위젯은 기본(그 묶음 전부)으로 남는다.
class WidgetConfigActivity : FlutterActivity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        widgetId = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        if (widgetId != AppWidgetManager.INVALID_APPWIDGET_ID) HaWidget.refresh(applicationContext, widgetId)
        super.onCreate(savedInstanceState)
    }

    override fun getDartEntrypointFunctionName() = "widgetConfigMain"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WidgetChannel.attach(this, flutterEngine, configId = widgetId) { finish() }
    }
}
