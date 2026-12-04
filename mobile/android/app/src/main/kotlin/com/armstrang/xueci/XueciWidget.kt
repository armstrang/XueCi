package com.armstrang.xueci

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import kotlin.math.ceil
import kotlin.math.max

/**
 * Home-screen realm widget (v14): the app's painted sky behind the learner's realm in brush, its pinyin and meaning,
 * the stage and its progress, today's practice, the cultivation days and Start (4×2); at 2×2 the stage as a ring
 * around the realm with today's practice. The app sends ready-made, localised text (App.syncWidget) whenever
 * something changed; it is kept in SharedPreferences "widget" so the widget can draw itself while the app is closed.
 * The skies are PNGs the app paints into its files folder (widget_sky_pagi/sore/malam.png): by day the morning sky
 * before 15:00 and the afternoon one after, in dark mode the night (so the day and night colours of the text always
 * match their sky). A tap opens the app; Start opens today's practice. Nothing leaves the phone.
 */
class XueciWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) draw(c, m, id)
    }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, o: Bundle) {
        draw(c, m, id)
    }

    companion object {
        private const val PREFS = "widget"

        /** the text that asks the app to open today's practice (MainActivity passes it on like a widget word) */
        const val START = "!session"

        @Volatile
        private var brush: Typeface? = null

        @Volatile
        private var serif: Typeface? = null

        fun save(c: Context, json: String) {
            c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("data", json).apply()
            update(c)
        }

        fun update(c: Context) {
            val m = AppWidgetManager.getInstance(c)
            val ids = m.getAppWidgetIds(ComponentName(c, XueciWidget::class.java))
            if (ids != null) for (id in ids) draw(c, m, id)
        }

        private fun draw(c: Context, m: AppWidgetManager, id: Int) {
            val o = try {
                c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("data", null)?.let { JSONObject(it) }
            } catch (_: Exception) {
                null
            }
            // one sky and one realm picture for both sizes (the same Bitmap is sent once)
            val sky = sky(c)
            val realm = realmBitmap(c, o?.optString("r", "凡人") ?: "学词")
            val views = if (Build.VERSION.SDK_INT >= 31) {
                RemoteViews(
                    mapOf(
                        SizeF(110f, 110f) to views(c, o, true, sky, realm),
                        SizeF(200f, 100f) to views(c, o, false, sky, realm),
                    )
                )
            } else {
                val w = m.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                views(c, o, w in 1..199, sky, realm)
            }
            try {
                m.updateAppWidget(id, views)
            } catch (_: Exception) {
            }
        }

        private fun night(c: Context) =
            (c.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

        /** the painted sky for now, scaled to 640 px across (small enough to pass to the launcher), or null */
        private fun sky(c: Context): Bitmap? {
            val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
            val key = when {
                night(c) -> "malam"
                hour in 5..14 -> "pagi"
                else -> "sore"
            }
            val f = File(c.filesDir, "widget_sky_$key.png")
            if (!f.exists()) return null
            return try {
                val o = BitmapFactory.Options().apply { inPreferredConfig = Bitmap.Config.RGB_565 }
                val b = BitmapFactory.decodeFile(f.path, o) ?: return null
                if (b.width <= 640) {
                    b
                } else {
                    val s = Bitmap.createScaledBitmap(b, 640, max(1, b.height * 640 / b.width), true)
                    if (s != b) b.recycle()
                    s
                }
            } catch (_: Throwable) {
                null
            }
        }

        /** the realm's hanzi in the app's brush (white, tinted by the layout); the serif when the brush lacks one */
        private fun realmBitmap(c: Context, h: String): Bitmap {
            val tb = brush ?: try {
                Typeface.createFromAsset(c.assets, "flutter_assets/assets/fonts/brush.ttf")
            } catch (_: Exception) {
                null
            }.also { brush = it }
            val ts = serif ?: try {
                Typeface.createFromAsset(c.assets, "flutter_assets/assets/fonts/serif-sc-900.ttf")
            } catch (_: Exception) {
                Typeface.create(Typeface.SERIF, Typeface.BOLD)
            }.also { serif = it }
            val px = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 40f, c.resources.displayMetrics)
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = tb ?: ts
                if (tb == null || !hasGlyph(h)) typeface = ts
                textSize = px
                color = Color.WHITE
            }
            val fm = p.fontMetrics
            val wpx = max(1, ceil(p.measureText(h)).toInt() + 4)
            val hpx = max(1, ceil(fm.descent - fm.ascent).toInt())
            val b = Bitmap.createBitmap(wpx, hpx, Bitmap.Config.ALPHA_8)
            Canvas(b).drawText(h, 2f, -fm.ascent, p)
            return b
        }

        private fun views(c: Context, o: JSONObject?, small: Boolean, sky: Bitmap?, realm: Bitmap): RemoteViews {
            val v = RemoteViews(c.packageName, if (small) R.layout.widget_xueci_small else R.layout.widget_xueci)
            val open = Intent(c, MainActivity::class.java).setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            v.setOnClickPendingIntent(
                R.id.w_root,
                PendingIntent.getActivity(c, 11, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
            )
            if (sky != null) {
                v.setImageViewBitmap(R.id.w_sky, sky)
                v.setViewVisibility(R.id.w_sky, View.VISIBLE)
            }
            v.setImageViewBitmap(R.id.w_realm_img, realm)
            if (o == null) {
                // added before the app was ever opened: a quiet invitation
                v.setContentDescription(R.id.w_realm_img, c.getString(R.string.app_name))
                v.setTextViewText(R.id.w_today, c.getString(R.string.widget_empty))
                if (small) {
                    v.setProgressBar(R.id.w_ring, 100, 0, false)
                } else {
                    v.setTextViewText(R.id.w_py, "xuécí")
                    v.setTextViewText(R.id.w_mean, c.getString(R.string.app_name))
                    v.setTextViewText(R.id.w_stage, "")
                    v.setViewVisibility(R.id.w_prog, View.GONE)
                    v.setViewVisibility(R.id.w_days, View.GONE)
                    v.setViewVisibility(R.id.w_go, View.GONE)
                }
                return v
            }
            val r = o.optString("r", "凡人")
            v.setContentDescription(R.id.w_realm_img, "$r ${o.optString("py", "")}. ${o.optString("m", "")}")
            val t = o.optString("t", "")
            val tl = o.optString("tl", "")
            val p = o.optInt("p", 0).coerceIn(0, 100)
            if (small) {
                v.setProgressBar(R.id.w_ring, 100, p, false)
                v.setTextViewText(R.id.w_today, t)
                return v
            }
            v.setTextViewText(R.id.w_py, o.optString("py", ""))
            v.setTextViewText(R.id.w_mean, o.optString("m", ""))
            v.setTextViewText(R.id.w_stage, o.optString("s", ""))
            v.setViewVisibility(R.id.w_prog, View.VISIBLE)
            v.setProgressBar(R.id.w_prog, 100, p, false)
            v.setViewVisibility(R.id.w_today, if (t.isEmpty()) View.GONE else View.VISIBLE)
            v.setTextViewText(R.id.w_today, if (tl.isEmpty()) t else "$tl · $t")
            v.setViewVisibility(R.id.w_days, View.VISIBLE)
            v.setTextViewText(R.id.w_days, (if (o.optBoolean("lit", false)) "香 ✓ " else "香 ") + o.optString("d", ""))
            val go = o.optString("go", "")
            if (go.isNotEmpty()) {
                val start = Intent(c, MainActivity::class.java)
                    .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    .putExtra(XueciWordWidget.EXTRA_WORD, START)
                v.setTextViewText(R.id.w_go, go)
                v.setViewVisibility(R.id.w_go, View.VISIBLE)
                v.setOnClickPendingIntent(
                    R.id.w_go,
                    PendingIntent.getActivity(c, 12, start, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
                )
            } else {
                v.setViewVisibility(R.id.w_go, View.GONE)
            }
            return v
        }
    }
}
