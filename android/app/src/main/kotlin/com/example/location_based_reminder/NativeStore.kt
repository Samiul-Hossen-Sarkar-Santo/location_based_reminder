package com.example.location_based_reminder

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * Small on-device store for everything the native side needs while the
 * Flutter UI is not running: scheduled alarms, notifications that must stay
 * visible until handled, user actions waiting for the app, UI labels in the
 * user's language and the home-screen widget contents.
 *
 * Nothing here needs the network, so reminders keep working offline.
 */
object NativeStore {
    private const val PREFS = "lbr_native"
    private const val ALARMS = "alarms"
    private const val STICKY = "sticky"
    private const val EVENTS = "events"
    private const val LABELS = "labels"
    private const val WIDGET = "widget"
    private const val HAS_PLACES = "has_place_reminders"

    private fun prefs(ctx: Context): SharedPreferences =
        ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ---- alarms -----------------------------------------------------------

    fun alarms(ctx: Context): List<JSONObject> = readArray(ctx, ALARMS)

    fun setAlarms(ctx: Context, list: List<JSONObject>) = writeArray(ctx, ALARMS, list)

    fun alarm(ctx: Context, key: String): JSONObject? =
        alarms(ctx).firstOrNull { it.optString("key") == key }

    fun removeAlarm(ctx: Context, key: String) =
        setAlarms(ctx, alarms(ctx).filterNot { it.optString("key") == key })

    fun putAlarm(ctx: Context, alarm: JSONObject) {
        val key = alarm.optString("key")
        setAlarms(ctx, alarms(ctx).filterNot { it.optString("key") == key } + alarm)
    }

    // ---- sticky (must-handle) notifications ------------------------------

    fun stickies(ctx: Context): Map<String, JSONObject> {
        val raw = prefs(ctx).getString(STICKY, null) ?: return emptyMap()
        return try {
            val obj = JSONObject(raw)
            obj.keys().asSequence().associateWith { obj.getJSONObject(it) }
        } catch (e: Exception) {
            emptyMap()
        }
    }

    fun sticky(ctx: Context, rid: String): JSONObject? = stickies(ctx)[rid]

    fun putSticky(ctx: Context, rid: String, data: JSONObject) {
        val all = stickies(ctx).toMutableMap()
        all[rid] = data
        writeStickies(ctx, all)
    }

    fun removeSticky(ctx: Context, rid: String) {
        val all = stickies(ctx).toMutableMap()
        if (all.remove(rid) != null) writeStickies(ctx, all)
    }

    private fun writeStickies(ctx: Context, all: Map<String, JSONObject>) {
        val obj = JSONObject()
        all.forEach { (k, v) -> obj.put(k, v) }
        prefs(ctx).edit().putString(STICKY, obj.toString()).apply()
    }

    // ---- events waiting for the Flutter side ------------------------------

    @Synchronized
    fun addEvent(ctx: Context, event: JSONObject) {
        writeArray(ctx, EVENTS, readArray(ctx, EVENTS) + event)
    }

    fun hasPendingDone(ctx: Context, rid: String): Boolean =
        readArray(ctx, EVENTS).any { it.optString("rid") == rid && it.optString("action") == "done" }

    @Synchronized
    fun takeEvents(ctx: Context): List<JSONObject> {
        val list = readArray(ctx, EVENTS)
        if (list.isNotEmpty()) writeArray(ctx, EVENTS, emptyList())
        return list
    }

    // ---- labels / widget / flags -----------------------------------------

    fun labels(ctx: Context): JSONObject =
        prefs(ctx).getString(LABELS, null)?.let { runCatching { JSONObject(it) }.getOrNull() }
            ?: JSONObject()

    fun setLabels(ctx: Context, labels: JSONObject) =
        prefs(ctx).edit().putString(LABELS, labels.toString()).apply()

    fun label(ctx: Context, key: String, fallback: String): String =
        labels(ctx).optString(key, fallback).ifEmpty { fallback }

    fun widget(ctx: Context): JSONObject? =
        prefs(ctx).getString(WIDGET, null)?.let { runCatching { JSONObject(it) }.getOrNull() }

    fun setWidget(ctx: Context, data: JSONObject) =
        prefs(ctx).edit().putString(WIDGET, data.toString()).apply()

    fun hasPlaceReminders(ctx: Context): Boolean = prefs(ctx).getBoolean(HAS_PLACES, false)

    fun setHasPlaceReminders(ctx: Context, value: Boolean) =
        prefs(ctx).edit().putBoolean(HAS_PLACES, value).apply()

    // ---- helpers ----------------------------------------------------------

    private fun readArray(ctx: Context, key: String): List<JSONObject> {
        val raw = prefs(ctx).getString(key, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { arr.getJSONObject(it) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun writeArray(ctx: Context, key: String, list: List<JSONObject>) {
        val arr = JSONArray()
        list.forEach { arr.put(it) }
        // commit(): receivers may be killed right after returning.
        prefs(ctx).edit().putString(key, arr.toString()).commit()
    }
}
