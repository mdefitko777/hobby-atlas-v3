package com.mdefitko.hobbyatlas

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.PopupMenu
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.max
import kotlin.math.min

// 위젯의 QR — 앱을 켜지 않고 (Flutter 없이) 바탕 화면 위에 내 트레이너 ID 와 서포트 티켓 QR 을 흰 판에 같이 띄운다.
// 2026-12-26 주인: 앱 안의 배틀 추천을 그대로 두고 QR 만 보고 싶다 · 트레이너 ID 와 서포트 티켓을 같이 · 위아래로 놓여도 티켓을 고른다.
// 화면이 넓으면(Fold 펼침) 왼쪽 · 오른쪽, 좁으면 위 · 아래 (기계는 한 번에 하나를 읽으니 둘을 떼어 놓는다).
// 티켓은 이름 옆 ▾ 를 눌러 목록에서 바꾼다 (주인: 아래로 펼쳐 고르는 것).
// 그림은 Flutter 가 써 둔다 ("hobbyatlas/widgets" 통로 — lib/home_widgets.dart pushQr · pushTickets):
//   filesDir/widget_qr.png = 트레이너 ID, filesDir/widget_tickets/index.json + <n>_qr.png = 지금 서포트 티켓.
// 고른 티켓은 위젯 설정(ha_widgets 의 qr_ticket) — 앱의 태그스타 QR 칸과 같이 쓴다.
// 둘 다 아직 없으면 앱의 태그스타 화면(QR 같이)을 연다. 이 창이 떠 있는 동안 화면을 가장 밝게. 밖을 누르거나 뒤로 가면 닫힌다.
class QrPopupActivity : Activity() {
    companion object {
        private const val FILE = "widget_qr.png"
        private const val TICKETS = "widget_tickets"
        private const val PICK = "qr_ticket"

        fun file(c: Context) = File(c.filesDir, FILE)

        private fun dir(c: Context) = File(c.filesDir, TICKETS)

        private fun prefs(c: Context) = c.getSharedPreferences("ha_widgets", Context.MODE_PRIVATE)

        fun picked(c: Context): String? = prefs(c).getString(PICK, null)

        fun pick(c: Context, id: String?) = prefs(c).edit().apply { if (id == null) remove(PICK) else putString(PICK, id) }.apply()

        /** Flutter 가 보낸 티켓들 [{id, name, qr: ByteArray}] 을 통째로 바꿔 쓴다 (트레이너 ID 이름은 앱 말로) */
        fun writeTickets(c: Context, list: List<*>, accountLabel: String?) {
            prefs(c).edit().putString("qr_account_label", accountLabel ?: "트레이너 ID").apply()
            val d = dir(c)
            d.deleteRecursively()
            d.mkdirs()
            val index = JSONArray()
            list.forEachIndexed { i, any ->
                val m = any as? Map<*, *> ?: return@forEachIndexed
                val qr = m["qr"] as? ByteArray ?: return@forEachIndexed
                File(d, "${i}_qr.png").writeBytes(qr)
                index.put(JSONObject().put("id", m["id"]?.toString()).put("name", m["name"]?.toString() ?: "").put("n", i))
            }
            File(d, "index.json").writeText(index.toString())
        }

        fun intent(c: Context) = Intent(c, QrPopupActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    private data class Ticket(val id: String, val name: String, val n: Int)

    private fun tickets(): List<Ticket> = try {
        val a = JSONArray(File(dir(this), "index.json").readText())
        (0 until a.length()).map { a.getJSONObject(it) }.map { Ticket(it.getString("id"), it.optString("name"), it.getInt("n")) }
    } catch (e: Exception) {
        emptyList()
    }

    private fun bitmap(f: File): Bitmap? = if (f.exists()) BitmapFactory.decodeFile(f.path) else null

    private lateinit var tickets: List<Ticket>
    private var account: Bitmap? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        account = bitmap(file(this))
        tickets = tickets()
        if (account == null && tickets.isEmpty()) {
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
        show()
    }

    /** 판을 (다시) 그린다 — 티켓을 바꿀 때도 */
    private fun show() {
        val dp = resources.displayMetrics.density
        val w = resources.displayMetrics.widthPixels
        val h = resources.displayMetrics.heightPixels
        val wide = w > h // Fold 펼침 · 가로 — 왼쪽 · 오른쪽
        val ticket = tickets.firstOrNull { it.id == picked(this) } ?: tickets.firstOrNull()
        val qrs = listOfNotNull(
            account?.let { it to (prefs(this).getString("qr_account_label", null) ?: "트레이너 ID") },
            ticket?.let { t -> bitmap(File(dir(this), "${t.n}_qr.png"))?.let { it to t.name } },
        )
        val label = (28 * dp).toInt()
        val pad = (16 * dp).toInt()
        val gap = (28 * dp).toInt() // 두 QR 사이 — 기계가 하나만 보게 떼어 둔다
        val side = if (wide || qrs.size == 1) {
            min(((h * 0.86f) - label - 2 * pad).toInt(), ((w * 0.9f - 2 * pad - gap) / qrs.size).toInt())
        } else {
            min((w * 0.8f).toInt(), (((h * 0.88f) - 2 * pad - gap) / 2 - label).toInt())
        }

        val root = FrameLayout(this).apply {
            setBackgroundColor(0x99000000.toInt())
            setOnClickListener { close() }
        }
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(pad, pad, pad, pad)
            background = GradientDrawable().apply {
                cornerRadius = 24 * dp
                setColor(0xFFFFFFFF.toInt()) // 밤 모드에서도 흰 바탕 (기계가 읽게)
            }
            isClickable = true // 판 안을 눌러도 닫히지 않게
        }
        val pair = LinearLayout(this).apply {
            orientation = if (wide) LinearLayout.HORIZONTAL else LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        qrs.forEachIndexed { i, (bmp, name) ->
            val isTicket = ticket != null && i == qrs.lastIndex && (account == null || i == 1)
            val canPick = isTicket && tickets.size > 1
            val one = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                contentDescription = name
            }
            one.addView(
                ImageView(this).apply {
                    // 칸이 번지지 않게 (QR 은 또렷하게 키운다)
                    setImageDrawable(BitmapDrawable(resources, bmp).apply { isFilterBitmap = false })
                    scaleType = ImageView.ScaleType.FIT_CENTER
                },
                LinearLayout.LayoutParams(max(side, 1), max(side, 1)),
            )
            one.addView(
                TextView(this).apply {
                    text = if (canPick) "$name  ▾" else name
                    setTextColor(0xFF222222.toInt())
                    textSize = if (canPick) 15f else 14f
                    gravity = Gravity.CENTER
                    maxLines = 1
                    if (canPick) {
                        contentDescription = name
                        setOnClickListener { v -> pickMenu(v, ticket) }
                    }
                },
                LinearLayout.LayoutParams(max(side, 1), label),
            )
            pair.addView(
                one,
                LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
                    if (i > 0) if (wide) leftMargin = gap else topMargin = gap
                },
            )
        }
        card.addView(pair)
        root.addView(card, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
        setContentView(root)
    }

    /** 티켓 이름의 ▾ — 지금 서포트 티켓 목록에서 고르기 */
    private fun pickMenu(anchor: View, current: Ticket?) {
        val menu = PopupMenu(this, anchor)
        tickets.forEachIndexed { i, t ->
            menu.menu.add(0, i, i, t.name).apply {
                isCheckable = true
                isChecked = t.id == current?.id
            }
        }
        menu.setOnMenuItemClickListener { item ->
            pick(this, tickets[item.itemId].id)
            show()
            true
        }
        menu.show()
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
