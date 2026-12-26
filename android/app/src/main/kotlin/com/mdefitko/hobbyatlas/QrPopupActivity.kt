package com.mdefitko.hobbyatlas

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import java.io.File
import kotlin.math.min

// 위젯의 QR — 앱을 켜지 않고 (Flutter 없이) 바탕 화면 위에 내 트레이너 ID QR 을 흰 판에 크게 띄운다.
// 2026-12-26 주인: 앱 안의 배틀 추천을 그대로 두고 QR 만 보고 싶다 (전에는 앱이 QR 지갑으로 바뀌어 배틀 추천이 닫혔다).
// 그림은 Flutter 가 QR 지갑에 넣거나 바꿀 때 써 둔 filesDir/widget_qr.png ("hobbyatlas/widgets" 통로 qrImage —
// lib/home_widgets.dart pushQr). 아직 없으면 앱의 태그스타 화면(QR 같이)을 연다.
// 기계가 잘 읽게 이 창이 떠 있는 동안 화면을 가장 밝게. 밖을 누르거나 뒤로 가면 닫힌다.
class QrPopupActivity : Activity() {
    companion object {
        private const val FILE = "widget_qr.png"

        fun file(c: Context) = File(c.filesDir, FILE)

        fun intent(c: Context) = Intent(c, QrPopupActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val f = file(this)
        val bmp = if (f.exists()) BitmapFactory.decodeFile(f.path) else null
        if (bmp == null) {
            startActivity(
                Intent(this, MainActivity::class.java).apply {
                    action = Intent.ACTION_VIEW
                    data = Uri.parse("hobbyatlas://open/mz-qr")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                },
            )
            close()
            return
        }
        window.attributes = window.attributes.apply { screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL }
        val dp = resources.displayMetrics.density
        val metrics = resources.displayMetrics
        val side = (min(metrics.widthPixels, metrics.heightPixels) * 0.8f).toInt()
        val pad = (20 * dp).toInt()

        val root = FrameLayout(this).apply {
            setBackgroundColor(0x99000000.toInt())
            setOnClickListener { close() }
        }
        val card = FrameLayout(this).apply {
            setPadding(pad, pad, pad, pad)
            background = GradientDrawable().apply {
                cornerRadius = 24 * dp
                setColor(0xFFFFFFFF.toInt()) // 밤 모드에서도 흰 바탕 (기계가 읽게)
            }
            isClickable = true // 판 안을 눌러도 닫히지 않게
            contentDescription = "QR"
        }
        card.addView(
            ImageView(this).apply {
                // 칸이 번지지 않게 (QR 은 또렷하게 키운다)
                setImageDrawable(BitmapDrawable(resources, bmp).apply { isFilterBitmap = false })
                scaleType = ImageView.ScaleType.FIT_CENTER
                adjustViewBounds = true
            },
            FrameLayout.LayoutParams(side, side),
        )
        root.addView(card, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
        setContentView(root)
    }

    override fun onStop() {
        super.onStop()
        if (!isFinishing) finish() // 홈 버튼 등으로 떠나면 남겨 두지 않는다
    }

    private fun close() {
        finish()
        @Suppress("DEPRECATION")
        overridePendingTransition(0, 0)
    }
}
