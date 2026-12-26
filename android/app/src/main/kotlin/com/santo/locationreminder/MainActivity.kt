package com.santo.locationreminder

import android.Manifest
import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/** Lets receivers tell a running Flutter UI that something changed. */
object FlutterBridge {
    @Volatile
    var channel: MethodChannel? = null

    fun notifyChanged() {
        Handler(Looper.getMainLooper()).post {
            channel?.invokeMethod("nativeChanged", null)
        }
    }
}

class MainActivity : FlutterActivity() {
    private var pendingPermission: MethodChannel.Result? = null

    // Keep one Flutter engine alive for the whole process. Closing the screen
    // (Back, or swiping it from recents while location tracking runs) then
    // does not stop the Dart code that watches your location.
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        FlutterEngineCache.getInstance().get(ENGINE_ID)?.let { return it }
        val engine = FlutterEngine(context.applicationContext)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
        return engine
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result -> handle(call, result) }
        FlutterBridge.channel = channel
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) captureIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureIntent(intent)
    }

    /** Turns a launch intent (notification, widget, share) into an app action. */
    private fun captureIntent(intent: Intent?) {
        intent ?: return
        val action: JSONObject? = when {
            intent.action == Intent.ACTION_SEND && intent.type?.startsWith("text/") == true -> {
                val text = listOfNotNull(
                    intent.getStringExtra(Intent.EXTRA_SUBJECT),
                    intent.getStringExtra(Intent.EXTRA_TEXT),
                ).joinToString("\n")
                if (text.isBlank()) null else JSONObject().put("type", "share").put("text", text)
            }
            intent.hasExtra(Notifier.EXTRA_ACTION) ->
                JSONObject()
                    .put("type", intent.getStringExtra(Notifier.EXTRA_ACTION))
                    .put("rid", intent.getStringExtra(Notifier.EXTRA_RID) ?: "")
            else -> null
        }
        if (action != null) {
            pendingAction = action
            FlutterBridge.channel?.invokeMethod("actionAvailable", null)
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val ctx = applicationContext
        try {
            when (call.method) {
                "takePendingAction" -> {
                    result.success(pendingAction?.let { toMap(it) })
                    pendingAction = null
                }
                "setLabels" -> {
                    NativeStore.setLabels(ctx, JSONObject(call.arguments as Map<*, *>))
                    Notifier.ensureChannels(ctx)
                    result.success(null)
                }
                "scheduleAlarms" -> {
                    val list = (call.arguments as List<*>).map { JSONObject(it as Map<*, *>) }
                    Alarms.replaceAll(ctx, list)
                    result.success(null)
                }
                "showDue" -> {
                    val data = JSONObject(call.arguments as Map<*, *>)
                    // A Done press the app has not read yet wins over a re-show.
                    if (NativeStore.hasPendingDone(ctx, data.optString("rid"))) {
                        result.success(null)
                        return
                    }
                    val existing = NativeStore.sticky(ctx, data.optString("rid"))
                    // Already showing the same occurrence: refresh quietly.
                    val silent = existing != null && existing.optLong("occ") == data.optLong("occ")
                    Notifier.showDue(ctx, data, silent)
                    result.success(null)
                }
                "dismiss" -> {
                    Notifier.dismiss(ctx, call.argument<String>("rid")!!, call.argument<Int>("notifId"))
                    result.success(null)
                }
                "dueIds" -> result.success(NativeStore.stickies(ctx).keys.toList())
                "takeEvents" -> result.success(NativeStore.takeEvents(ctx).map { toMap(it) })
                "setHasPlaceReminders" -> {
                    val has = call.arguments as Boolean
                    NativeStore.setHasPlaceReminders(ctx, has)
                    if (!has) Notifier.cancelResumeHint(ctx)
                    result.success(null)
                }
                "cancelResumeHint" -> {
                    Notifier.cancelResumeHint(ctx)
                    result.success(null)
                }
                "updateWidget" -> {
                    NativeStore.setWidget(ctx, JSONObject(call.arguments as Map<*, *>))
                    ReminderWidget.updateAll(ctx)
                    result.success(null)
                }
                "mapsCredentials" -> result.success(mapsCredentials(ctx))
                "status" -> result.success(status(ctx))
                "requestNotificationPermission" -> requestNotificationPermission(result)
                "openNotificationSettings" -> {
                    openSettings(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                    )
                    result.success(null)
                }
                "openExactAlarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        openSettings(
                            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")),
                        )
                    }
                    result.success(null)
                }
                "requestIgnoreBattery" -> {
                    requestIgnoreBattery()
                    result.success(null)
                }
                "openMapsUrl" -> result.success(openMapsUrl(call.arguments as String))
                "saveFile" -> {
                    val text = call.argument<String>("text")!!
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/json")
                        .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                    askForFile(FileRequest(result, text), intent)
                }
                "openFile" -> {
                    // Any type: some apps do not label .json files as JSON.
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("*/*")
                    askForFile(FileRequest(result, null), intent)
                }
                "openAutostart" -> result.success(openAutostart())
                "openAppSettings" -> {
                    openSettings(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("native_error", e.message, null)
        }
    }

    /**
     * The Maps key from the manifest plus what Google needs to check an
     * Android-restricted key on web calls (Places): package and signing SHA-1.
     */
    @Suppress("DEPRECATION")
    private fun mapsCredentials(ctx: Context): Map<String, String> {
        val pm = ctx.packageManager
        val meta = pm.getApplicationInfo(ctx.packageName, PackageManager.GET_META_DATA).metaData
        val key = meta?.getString("com.google.android.geo.API_KEY") ?: ""
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pm.getPackageInfo(ctx.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                .signingInfo?.apkContentsSigners
        } else {
            pm.getPackageInfo(ctx.packageName, PackageManager.GET_SIGNATURES).signatures
        }
        val cert = signatures?.firstOrNull()?.let { sig ->
            java.security.MessageDigest.getInstance("SHA-1").digest(sig.toByteArray())
                .joinToString("") { "%02X".format(it) }
        } ?: ""
        return mapOf("key" to key, "package" to ctx.packageName, "cert" to cert)
    }

    private fun status(ctx: Context): Map<String, Any> {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return mapOf(
            "notifications" to Notifier.canPost(ctx),
            "exactAlarms" to Alarms.canScheduleExact(ctx),
            "batteryUnrestricted" to pm.isIgnoringBatteryOptimizations(packageName),
            "manufacturer" to Build.MANUFACTURER.lowercase(),
            "sdk" to Build.VERSION.SDK_INT,
        )
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(Notifier.canPost(this))
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFICATIONS) {
            pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            pendingPermission = null
        }
    }

    /** A file being chosen: [text] to write to it, or null to read it. */
    private class FileRequest(val result: MethodChannel.Result, val text: String?) {
        fun cancel() = result.success(if (text != null) false else mapOf("cancelled" to true))
    }

    @Suppress("DEPRECATION")
    private fun askForFile(request: FileRequest, intent: Intent) {
        // Throws if there is no file picker; handle() reports that.
        startActivityForResult(intent, REQ_FILE)
        pendingFile?.cancel()
        pendingFile = request
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_FILE) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val request = pendingFile ?: return
        pendingFile = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            request.cancel()
            return
        }
        // Off the main thread: the file may live in a cloud drive.
        val resolver = applicationContext.contentResolver
        Thread {
            val answer: Any? = try {
                if (request.text != null) {
                    resolver.openOutputStream(uri, "wt")!!.use { it.write(request.text.toByteArray()) }
                    true
                } else {
                    mapOf("text" to resolver.openInputStream(uri)!!.use { readText(it) })
                }
            } catch (e: Exception) {
                null
            }
            Handler(Looper.getMainLooper()).post { request.result.success(answer) }
        }.start()
    }

    /** Reads a text file; gives up on anything far too big to be an export. */
    private fun readText(input: java.io.InputStream): String {
        val out = java.io.ByteArrayOutputStream()
        val buffer = ByteArray(16 * 1024)
        while (true) {
            val n = input.read(buffer)
            if (n < 0) return out.toString("UTF-8")
            out.write(buffer, 0, n)
            if (out.size() > MAX_FILE_BYTES) throw java.io.IOException("File too large")
        }
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBattery() {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (pm.isIgnoringBatteryOptimizations(packageName)) {
            openSettings(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        } else {
            openSettings(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")),
            )
        }
    }

    /** Xiaomi / Oppo / Vivo etc. have their own "autostart" screens. */
    private fun openAutostart(): Boolean {
        val candidates = listOf(
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            ComponentName("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            ComponentName("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
        )
        for (c in candidates) {
            val intent = Intent().setComponent(c).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (packageManager.resolveActivity(intent, 0) != null) {
                try {
                    startActivity(intent)
                    return true
                } catch (e: Exception) {
                    // try the next one
                }
            }
        }
        openSettings(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        return false
    }

    /** Opens a Google Maps link in the Maps app, or the browser without it. */
    private fun openMapsUrl(url: String): Boolean {
        if (!url.startsWith("https://www.google.com/maps/")) return false
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private fun openSettings(intent: Intent) {
        try {
            startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
    }

    private fun toMap(obj: JSONObject): Map<String, Any?> =
        obj.keys().asSequence().associateWith { key ->
            when (val v = obj.get(key)) {
                JSONObject.NULL -> null
                is JSONObject -> toMap(v)
                is JSONArray -> (0 until v.length()).map { v.get(it) }
                else -> v
            }
        }

    companion object {
        private const val CHANNEL = "lbr/native"
        private const val ENGINE_ID = "main_engine"
        private const val REQ_NOTIFICATIONS = 4711
        private const val REQ_FILE = 4712
        private const val MAX_FILE_BYTES = 10 * 1024 * 1024

        // Static, like the engine: Android may recreate the activity while
        // the file picker is open.
        private var pendingFile: FileRequest? = null

        @Volatile
        private var pendingAction: JSONObject? = null
    }
}
