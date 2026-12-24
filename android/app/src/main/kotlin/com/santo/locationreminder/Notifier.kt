package com.example.location_based_reminder

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONObject

/**
 * Posts the two kinds of reminder notifications:
 *
 * - "Heads-up" (pre-reminders): ordinary notifications. Swipe to dismiss,
 *   tap to open the reminder.
 * - "Due" (the reminder itself): stays until handled. It cannot be cleared
 *   with Clear all, and if Android lets the user swipe it away (Android 14+
 *   allows that for every app) it is put straight back. It goes away only via
 *   Done, Snooze or by opening it in the app.
 */
object Notifier {
    private const val CH_DUE = "reminders_due"
    private const val CH_PRE = "reminders_heads_up"
    private const val TAG_DUE = "due"
    private const val TAG_PRE = "pre"
    const val RESUME_ID = 7

    const val EXTRA_ACTION = "lbr_action"
    const val EXTRA_RID = "rid"

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(
                CH_DUE,
                NativeStore.label(ctx, "channelDue", "Due reminders"),
                NotificationManager.IMPORTANCE_HIGH,
            ).apply { enableVibration(true) },
        )
        nm.createNotificationChannel(
            NotificationChannel(
                CH_PRE,
                NativeStore.label(ctx, "channelPre", "Heads-up reminders"),
                NotificationManager.IMPORTANCE_DEFAULT,
            ),
        )
    }

    fun canPost(ctx: Context): Boolean = NotificationManagerCompat.from(ctx).areNotificationsEnabled()

    /** Intent that opens the app, optionally on one reminder. */
    fun openIntent(ctx: Context, action: String, rid: String?, requestCode: Int): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java)
            .setAction(Intent.ACTION_VIEW)
            .setData(Uri.parse("lbr://$action/" + Uri.encode(rid ?: "")))
            .putExtra(EXTRA_ACTION, action)
            .putExtra(EXTRA_RID, rid)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            ctx, requestCode, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun actionIntent(ctx: Context, action: String, rid: String, requestCode: Int): PendingIntent {
        val intent = Intent(ctx, ActionReceiver::class.java)
            .setAction(action)
            .setData(Uri.parse("lbr://action/" + Uri.encode(rid)))
            .putExtra(EXTRA_RID, rid)
        return PendingIntent.getBroadcast(
            ctx, requestCode, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    /**
     * Shows the must-handle notification for a reminder and remembers it so
     * it survives swipes and reboots.
     *
     * JSON: rid, notifId, title, body, occ, snooze (bool).
     */
    fun showDue(ctx: Context, data: JSONObject, silent: Boolean = false) {
        val rid = data.optString("rid")
        NativeStore.putSticky(ctx, rid, data)
        if (!canPost(ctx)) return
        ensureChannels(ctx)
        val id = data.optInt("notifId")
        val builder = NotificationCompat.Builder(ctx, CH_DUE)
            .setSmallIcon(R.drawable.ic_stat_reminder)
            .setContentTitle(data.optString("title"))
            .setContentText(data.optString("body"))
            .setStyle(NotificationCompat.BigTextStyle().bigText(data.optString("body")))
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(silent)
            .setContentIntent(openIntent(ctx, "open", rid, id))
            .setDeleteIntent(actionIntent(ctx, ActionReceiver.ACTION_REPOST, rid, id + 1))
            .addAction(
                0,
                NativeStore.label(ctx, "done", "Done"),
                actionIntent(ctx, ActionReceiver.ACTION_DONE, rid, id + 2),
            )
        if (data.optBoolean("snooze")) {
            builder.addAction(
                0,
                NativeStore.label(ctx, "snooze", "Snooze"),
                actionIntent(ctx, ActionReceiver.ACTION_SNOOZE, rid, id + 3),
            )
        }
        val notification = builder.build()
        notification.flags = notification.flags or
            android.app.Notification.FLAG_NO_CLEAR or
            android.app.Notification.FLAG_ONGOING_EVENT
        try {
            NotificationManagerCompat.from(ctx).notify(TAG_DUE, id, notification)
        } catch (e: SecurityException) {
            // Notification permission revoked; the reminder still shows in the app.
        }
    }

    /** Ordinary dismissible heads-up ("coming in 20 days"). */
    fun showPre(ctx: Context, alarm: JSONObject) {
        if (!canPost(ctx)) return
        ensureChannels(ctx)
        val rid = alarm.optString("rid")
        val id = alarm.optInt("notifId")
        val notification = NotificationCompat.Builder(ctx, CH_PRE)
            .setSmallIcon(R.drawable.ic_stat_reminder)
            .setContentTitle(alarm.optString("title"))
            .setContentText(alarm.optString("body"))
            .setStyle(NotificationCompat.BigTextStyle().bigText(alarm.optString("body")))
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openIntent(ctx, "open", rid, id + 4))
            .build()
        try {
            NotificationManagerCompat.from(ctx).notify(TAG_PRE, id, notification)
        } catch (e: SecurityException) {
        }
    }

    /** After a reboot: location tracking needs the app opened once. */
    fun showResumeHint(ctx: Context) {
        if (!canPost(ctx)) return
        ensureChannels(ctx)
        val notification = NotificationCompat.Builder(ctx, CH_PRE)
            .setSmallIcon(R.drawable.ic_stat_reminder)
            .setContentTitle(NativeStore.label(ctx, "resumeTitle", "Place reminders paused"))
            .setContentText(NativeStore.label(ctx, "resumeBody", "Tap to start watching your places again"))
            .setAutoCancel(true)
            .setContentIntent(openIntent(ctx, "open", null, RESUME_ID))
            .build()
        try {
            NotificationManagerCompat.from(ctx).notify(RESUME_ID, notification)
        } catch (e: SecurityException) {
        }
    }

    fun cancelResumeHint(ctx: Context) = NotificationManagerCompat.from(ctx).cancel(RESUME_ID)

    /** Removes a reminder's notifications and forgets its sticky state. */
    fun dismiss(ctx: Context, rid: String, notifId: Int?) {
        val id = notifId ?: NativeStore.sticky(ctx, rid)?.optInt("notifId")
        NativeStore.removeSticky(ctx, rid)
        if (id != null) {
            val nm = NotificationManagerCompat.from(ctx)
            nm.cancel(TAG_DUE, id)
            nm.cancel(TAG_PRE, id)
        }
    }

    /** Re-posts every remembered must-handle notification (after reboot). */
    fun restoreAll(ctx: Context) {
        NativeStore.stickies(ctx).values.forEach { showDue(ctx, it, silent = true) }
    }
}
