package com.example.location_based_reminder

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject

private fun event(rid: String, action: String, occ: Long, extra: Long = 0L) =
    JSONObject()
        .put("rid", rid)
        .put("action", action)
        .put("occ", occ)
        .put("extra", extra)
        .put("at", System.currentTimeMillis())

/** A scheduled reminder time (or a heads-up before it) has arrived. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val key = intent.getStringExtra("key") ?: return
        val alarm = NativeStore.alarm(ctx, key) ?: return
        NativeStore.removeAlarm(ctx, key)
        fire(ctx, alarm)
        ReminderWidget.updateAll(ctx)
        FlutterBridge.notifyChanged()
    }

    companion object {
        fun fire(ctx: Context, alarm: JSONObject) {
            val rid = alarm.optString("rid")
            if (alarm.optString("kind") == "pre") {
                Notifier.showPre(ctx, alarm)
                return
            }
            val due = JSONObject()
                .put("rid", rid)
                .put("notifId", alarm.optInt("notifId"))
                .put("title", alarm.optString("title"))
                .put("body", alarm.optString("body"))
                .put("occ", alarm.optLong("occ"))
                .put("snooze", alarm.optBoolean("allowSnooze", true))
            Notifier.showDue(ctx, due)
            NativeStore.addEvent(ctx, event(rid, "fired", alarm.optLong("occ")))
        }
    }
}

/** Done / Snooze buttons, and re-posting a swiped-away due notification. */
class ActionReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val rid = intent.getStringExtra(Notifier.EXTRA_RID) ?: return
        val sticky = NativeStore.sticky(ctx, rid)
        when (intent.action) {
            ACTION_REPOST -> {
                // Still unhandled: put it back. This is what makes it "stick".
                if (sticky != null) Notifier.showDue(ctx, sticky, silent = true)
                return
            }
            ACTION_DONE -> {
                Notifier.dismiss(ctx, rid, sticky?.optInt("notifId"))
                NativeStore.addEvent(ctx, event(rid, "done", sticky?.optLong("occ") ?: 0L))
            }
            ACTION_SNOOZE -> {
                if (sticky == null) return
                val minutes = NativeStore.labels(ctx).optInt("snoozeMinutes", 10).coerceAtLeast(1)
                val until = System.currentTimeMillis() + minutes * 60_000L
                Notifier.dismiss(ctx, rid, sticky.optInt("notifId"))
                Alarms.add(
                    ctx,
                    JSONObject()
                        .put("key", "snooze:$rid")
                        .put("rid", rid)
                        .put("kind", "main")
                        .put("at", until)
                        .put("occ", sticky.optLong("occ"))
                        .put("title", sticky.optString("title"))
                        .put("body", sticky.optString("body"))
                        .put("notifId", sticky.optInt("notifId"))
                        .put("snooze", true)
                        .put("allowSnooze", true),
                )
                NativeStore.addEvent(ctx, event(rid, "snooze", sticky.optLong("occ"), until))
            }
            else -> return
        }
        ReminderWidget.updateAll(ctx)
        FlutterBridge.notifyChanged()
    }

    companion object {
        const val ACTION_DONE = "com.example.location_based_reminder.DONE"
        const val ACTION_SNOOZE = "com.example.location_based_reminder.SNOOZE"
        const val ACTION_REPOST = "com.example.location_based_reminder.REPOST"
    }
}

/**
 * After a reboot, app update or clock change: re-arm alarms, show reminders
 * that came due while the phone was off and bring back unhandled ones.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val missed = Alarms.restore(ctx)
        missed.forEach { AlarmReceiver.fire(ctx, it) }
        Notifier.restoreAll(ctx)
        if (intent.action == Intent.ACTION_BOOT_COMPLETED &&
            NativeStore.hasPlaceReminders(ctx)
        ) {
            Notifier.showResumeHint(ctx)
        }
        ReminderWidget.updateAll(ctx)
    }
}
