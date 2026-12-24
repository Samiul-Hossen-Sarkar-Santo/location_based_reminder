package com.example.location_based_reminder

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONObject

/**
 * Schedules reminder alarms with AlarmManager. Alarms are exact where the
 * system allows it and fire even in Doze, without any network.
 *
 * Alarm JSON: key, rid, kind ("pre" | "main"), at (epoch ms), occ (epoch ms of
 * the occurrence), title, body, notifId, snooze (bool).
 */
object Alarms {
    const val ACTION_ALARM = "com.example.location_based_reminder.ALARM"

    private fun manager(ctx: Context) =
        ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    fun canScheduleExact(ctx: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager(ctx).canScheduleExactAlarms()

    private fun pendingIntent(ctx: Context, key: String, create: Boolean): PendingIntent? {
        val intent = Intent(ctx, AlarmReceiver::class.java)
            .setAction(ACTION_ALARM)
            .setData(Uri.parse("lbr://alarm/" + Uri.encode(key)))
            .putExtra("key", key)
        var flags = PendingIntent.FLAG_IMMUTABLE
        flags = if (create) flags or PendingIntent.FLAG_UPDATE_CURRENT
        else flags or PendingIntent.FLAG_NO_CREATE
        return PendingIntent.getBroadcast(ctx, 0, intent, flags)
    }

    /** Replaces every scheduled alarm with [list]. Past alarms are dropped. */
    fun replaceAll(ctx: Context, list: List<JSONObject>) {
        NativeStore.alarms(ctx).forEach { cancel(ctx, it.optString("key")) }
        val now = System.currentTimeMillis()
        val future = list.filter { it.optLong("at") > now }
        // Keep alarms created natively by the Snooze button: Flutter may not
        // know about them yet.
        val snoozes = NativeStore.alarms(ctx).filter {
            it.optBoolean("snooze") && it.optLong("at") > now &&
                future.none { f -> f.optString("key") == it.optString("key") }
        }
        val all = future + snoozes
        NativeStore.setAlarms(ctx, all)
        all.forEach { set(ctx, it) }
    }

    fun add(ctx: Context, alarm: JSONObject) {
        NativeStore.putAlarm(ctx, alarm)
        set(ctx, alarm)
    }

    fun cancel(ctx: Context, key: String) {
        pendingIntent(ctx, key, create = false)?.let {
            manager(ctx).cancel(it)
            it.cancel()
        }
    }

    /** Re-arms everything after a reboot or update. Returns missed main alarms. */
    fun restore(ctx: Context): List<JSONObject> {
        val now = System.currentTimeMillis()
        val all = NativeStore.alarms(ctx)
        val (future, past) = all.partition { it.optLong("at") > now }
        NativeStore.setAlarms(ctx, future)
        future.forEach { set(ctx, it) }
        return past.filter { it.optString("kind") == "main" }
    }

    private fun set(ctx: Context, alarm: JSONObject) {
        val key = alarm.optString("key")
        val at = alarm.optLong("at")
        val pi = pendingIntent(ctx, key, create = true) ?: return
        val am = manager(ctx)
        try {
            if (canScheduleExact(ctx)) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }
}
