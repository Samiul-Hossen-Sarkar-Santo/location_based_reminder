package com.example.location_based_reminder

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.view.View
import android.widget.RemoteViews

/**
 * 2x2 "Now" widget from the Tonal design: what is due now (peach), or else
 * what is up next (sky for time, sage for places), with its key fact set big.
 * Reads the same data the app writes for [ReminderWidget].
 */
class NowWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, build(ctx)) }
    }

    companion object {
        fun updateAll(ctx: Context) {
            val manager = AppWidgetManager.getInstance(ctx)
            val ids = manager.getAppWidgetIds(ComponentName(ctx, NowWidget::class.java))
            if (ids.isEmpty()) return
            val views = build(ctx)
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private fun build(ctx: Context): RemoteViews {
            val views = RemoteViews(ctx.packageName, R.layout.now_widget)
            val data = NativeStore.widget(ctx)
            val item = data?.optJSONArray("items")?.optJSONObject(0)
            val tone = item?.optString("tone") ?: "place"

            // Background, label colour and ink per kind.
            val (bg, label, ink) = when (tone) {
                "now" -> Triple(R.drawable.widget_now_bg, R.color.widget_now_label, R.color.widget_now_ink)
                "time" -> Triple(R.drawable.widget_next_time_bg, R.color.widget_time_accent, R.color.widget_time_ink)
                else -> Triple(R.drawable.widget_next_place_bg, R.color.widget_place_accent, R.color.widget_place_ink)
            }
            views.setInt(R.id.now_root, "setBackgroundResource", bg)
            views.setTextColorRes(ctx, R.id.now_label, label)
            views.setTextColorRes(ctx, R.id.now_fact, ink)
            views.setTextColorRes(ctx, R.id.now_title, ink)

            if (item == null) {
                views.setTextViewText(R.id.now_label, data?.optString("nextLabel") ?: "Up next")
                views.setTextViewText(R.id.now_fact, "")
                views.setViewVisibility(R.id.now_fact, View.GONE)
                views.setTextViewText(R.id.now_title, data?.optString("empty") ?: "Nothing coming up")
                views.setOnClickPendingIntent(R.id.now_root, Notifier.openIntent(ctx, "new", null, 9201))
                return views
            }

            val labelText = if (tone == "now") data.optString("nowLabel", "Now") else data.optString("nextLabel", "Up next")
            views.setTextViewText(R.id.now_label, labelText)
            // The key fact; places without one show where instead.
            val fact = item.optString("fact").ifEmpty { item.optString("caption") }
            views.setViewVisibility(R.id.now_fact, if (fact.isEmpty()) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.now_fact, fact)
            views.setTextViewText(R.id.now_title, item.optString("title"))
            views.setOnClickPendingIntent(
                R.id.now_root,
                Notifier.openIntent(ctx, "open", item.optString("rid"), 9200),
            )
            return views
        }
    }
}
