package com.example.location_based_reminder

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.view.View
import android.widget.RemoteViews

/**
 * Home-screen widget: the next few reminders plus "+" (new reminder) and a
 * microphone button (add by voice). Contents are written by the app.
 */
class ReminderWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, build(ctx)) }
    }

    companion object {
        private val rows = listOf(
            Triple(R.id.row1, R.id.row1_title, R.id.row1_sub),
            Triple(R.id.row2, R.id.row2_title, R.id.row2_sub),
            Triple(R.id.row3, R.id.row3_title, R.id.row3_sub),
        )

        fun updateAll(ctx: Context) {
            val manager = AppWidgetManager.getInstance(ctx)
            val ids = manager.getAppWidgetIds(ComponentName(ctx, ReminderWidget::class.java))
            NowWidget.updateAll(ctx)
            if (ids.isEmpty()) return
            val views = build(ctx)
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private fun build(ctx: Context): RemoteViews {
            val views = RemoteViews(ctx.packageName, R.layout.reminder_widget)
            val data = NativeStore.widget(ctx)
            views.setTextViewText(R.id.widget_header, data?.optString("header") ?: "Up next")
            val items = data?.optJSONArray("items")
            val count = items?.length() ?: 0
            rows.forEachIndexed { i, (row, title, sub) ->
                if (i < count) {
                    val item = items!!.getJSONObject(i)
                    views.setViewVisibility(row, View.VISIBLE)
                    views.setTextViewText(title, item.optString("title"))
                    val fact = item.optString("fact")
                    views.setTextViewText(sub, fact)
                    views.setViewVisibility(sub, if (fact.isEmpty()) View.GONE else View.VISIBLE)
                    // Tonal: each kind of reminder owns a colour.
                    val (bg, ink) = when (item.optString("tone")) {
                        "now" -> R.drawable.widget_row_now to R.color.widget_now_ink
                        "place" -> R.drawable.widget_row_place to R.color.widget_place_ink
                        else -> R.drawable.widget_row_time to R.color.widget_time_ink
                    }
                    views.setInt(row, "setBackgroundResource", bg)
                    views.setTextColorRes(ctx, title, ink)
                    views.setTextColorRes(ctx, sub, ink)
                    views.setOnClickPendingIntent(
                        row,
                        Notifier.openIntent(ctx, "open", item.optString("rid"), 9100 + i),
                    )
                } else {
                    views.setViewVisibility(row, View.GONE)
                }
            }
            views.setViewVisibility(R.id.widget_empty, if (count == 0) View.VISIBLE else View.GONE)
            views.setTextViewText(
                R.id.widget_empty,
                data?.optString("empty") ?: "Nothing coming up",
            )
            views.setOnClickPendingIntent(R.id.widget_root, Notifier.openIntent(ctx, "home", null, 9000))
            views.setOnClickPendingIntent(R.id.widget_add, Notifier.openIntent(ctx, "new", null, 9001))
            views.setOnClickPendingIntent(R.id.widget_voice, Notifier.openIntent(ctx, "voice", null, 9002))
            return views
        }
    }
}
