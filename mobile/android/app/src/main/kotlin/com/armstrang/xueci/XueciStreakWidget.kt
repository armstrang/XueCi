package com.armstrang.xueci

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.TimeZone

/**
 * Duolingo-style Streak home-screen widget:
 * - Responsive 2x2 (compact) and 4x2 (wide with 7-day circle strip) layouts via [onAppWidgetOptionsChanged].
 * - Visual state switches dynamically between "Lit" (warm fiery amber-gold when practiced today) and
 *   "At Risk" (twilight indigo reminder with glowing amber rim when today's flame isn't lit yet).
 * - Automatically detects local midnight rollover against `litDay` even before the user opens the app.
 * Tap anywhere on the widget to open Huhulingo directly.
 */
class XueciStreakWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) {
            m.updateAppWidget(id, views(c, m.getAppWidgetOptions(id)))
        }
    }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, newOptions: Bundle) {
        m.updateAppWidget(id, views(c, newOptions))
    }

    companion object {
        private const val PREFS = "widget"
        private val DAY_DOT_IDS = intArrayOf(
            R.id.ws_d0, R.id.ws_d1, R.id.ws_d2, R.id.ws_d3, R.id.ws_d4, R.id.ws_d5, R.id.ws_d6,
        )
        private val DAY_LBL_IDS = intArrayOf(
            R.id.ws_l0, R.id.ws_l1, R.id.ws_l2, R.id.ws_l3, R.id.ws_l4, R.id.ws_l5, R.id.ws_l6,
        )

        fun save(c: Context, json: String) {
            c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("data", json).apply()
            update(c)
        }

        fun update(c: Context) {
            val m = AppWidgetManager.getInstance(c)
            val ids = m.getAppWidgetIds(ComponentName(c, XueciStreakWidget::class.java))
            if (ids != null && ids.isNotEmpty()) {
                for (id in ids) {
                    m.updateAppWidget(id, views(c, m.getAppWidgetOptions(id)))
                }
            }
        }

        private fun localEpochDay(): Int {
            val now = System.currentTimeMillis()
            val offset = TimeZone.getDefault().getOffset(now)
            return ((now + offset) / 86_400_000L).toInt()
        }

        private fun views(c: Context, opts: Bundle?): RemoteViews {
            val minW = opts?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250) ?: 250
            val wide = minW >= 220
            val v = RemoteViews(c.packageName, if (wide) R.layout.widget_streak_wide else R.layout.widget_streak_compact)

            val open = Intent(c, MainActivity::class.java).setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            v.setOnClickPendingIntent(
                R.id.ws_root,
                PendingIntent.getActivity(c, 12, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
            )

            val o = try {
                c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("data", null)?.let { JSONObject(it) }
            } catch (_: Exception) {
                null
            }

            if (o == null) {
                v.setInt(R.id.ws_root, "setBackgroundResource", R.drawable.widget_streak_bg_risk)
                v.setImageViewResource(R.id.ws_flame, R.drawable.ic_streak_flame_dim)
                v.setTextViewText(R.id.ws_count, "0")
                v.setTextViewText(R.id.ws_unit, "DAY STREAK")
                v.setTextViewText(R.id.ws_status, c.getString(R.string.widget_empty))
                v.setInt(R.id.ws_status, "setBackgroundResource", R.drawable.widget_streak_pill_risk)
                if (wide) {
                    v.setTextViewText(R.id.ws_best, "")
                    v.setViewVisibility(R.id.ws_today, View.GONE)
                }
                return v
            }

            val savedStreak = o.optInt("streak", 0).coerceAtLeast(0)
            val savedBest = o.optInt("best", savedStreak).coerceAtLeast(savedStreak)
            val savedLit = o.optBoolean("lit", false)
            val litDay = o.optInt("litDay", -1)
            val today = localEpochDay()
            val dayDelta = if (litDay > 0 && today > litDay) (today - litDay) else 0

            // If local midnight rolled over since Flutter last synced, flip automatically to "At Risk"
            val litNow = savedLit && dayDelta == 0
            val effectiveStreak = if (dayDelta >= 3) 0 else savedStreak

            v.setInt(
                R.id.ws_root,
                "setBackgroundResource",
                if (litNow) R.drawable.widget_streak_bg_lit else R.drawable.widget_streak_bg_risk,
            )
            v.setImageViewResource(
                R.id.ws_flame,
                if (litNow) R.drawable.ic_streak_flame else R.drawable.ic_streak_flame_dim,
            )
            v.setTextViewText(R.id.ws_count, effectiveStreak.toString())
            v.setTextViewText(R.id.ws_unit, o.optString("stUnit", "DAY STREAK"))

            val statusText = when {
                litNow -> o.optString("stLit", "Streak kept alive!")
                effectiveStreak > 0 -> o.optString("stRisk", "Keep your streak alive!")
                else -> o.optString("stZero", "Start day 1 today!")
            }
            v.setTextViewText(R.id.ws_status, statusText)
            v.setInt(
                R.id.ws_status,
                "setBackgroundResource",
                if (litNow) R.drawable.widget_streak_pill_lit else R.drawable.widget_streak_pill_risk,
            )

            if (wide) {
                v.setTextViewText(R.id.ws_best, o.optString("stBest", "Best ${savedBest}d"))
                val t = o.optString("t", "")
                v.setViewVisibility(R.id.ws_today, if (t.isEmpty()) View.GONE else View.VISIBLE)
                v.setTextViewText(R.id.ws_today, t)

                val rawWeek = o.optJSONArray("week") ?: JSONArray()
                val rawLbls = o.optJSONArray("weekLbl") ?: JSONArray()
                val states = IntArray(7) { i -> if (i < rawWeek.length()) rawWeek.optInt(i, 0) else 0 }
                val lbls = Array(7) { i -> if (i < rawLbls.length()) rawLbls.optString(i, "") else "" }

                // Shift rolling 7-day strip forward cleanly if midnight passed without app open
                val shift = dayDelta.coerceIn(0, 7)
                val shiftedStates = IntArray(7) { i -> if (i + shift < 7) states[i + shift] else 0 }
                val weekCycle = o.optJSONArray("wCycle")
                val shiftedLbls = Array(7) { i ->
                    if (weekCycle != null && weekCycle.length() == 7) {
                        val dayNum = today - (6 - i)
                        val iso = (((dayNum + 3) % 7) + 7) % 7 // 0=Mon..6=Sun
                        weekCycle.optString(iso, lbls[i])
                    } else {
                        lbls[i]
                    }
                }

                for (i in 0 until 7) {
                    val isToday = i == 6
                    val st = shiftedStates[i]
                    val bgRes = when {
                        st == 1 -> R.drawable.widget_day_lit
                        st == 2 -> R.drawable.widget_day_rest
                        isToday && !litNow -> R.drawable.widget_day_today_risk
                        else -> R.drawable.widget_day_off
                    }
                    val sym = when {
                        st == 1 -> "✓"
                        st == 2 -> "•"
                        else -> ""
                    }
                    v.setInt(DAY_DOT_IDS[i], "setBackgroundResource", bgRes)
                    v.setTextViewText(DAY_DOT_IDS[i], sym)
                    v.setTextViewText(DAY_LBL_IDS[i], shiftedLbls[i])
                    v.setTextColor(
                        DAY_LBL_IDS[i],
                        if (isToday) 0xFFFFD166.toInt() else 0xFFA8A29E.toInt(),
                    )
                }
            }
            return v
        }
    }
}
