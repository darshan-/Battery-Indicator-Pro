package com.darshancomputing.BatteryIndicatorPro

import android.Manifest
import android.app.ActivityManager
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File

/**
 * Hosts the Flutter UI and exposes the battery monitor, database, alarms and
 * platform integrations to Dart through a single method/event channel pair.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var batteryReceiver: BroadcastReceiver? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AppNotifications.ensureChannels(this)
        if (SettingsStore(this).getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)) {
            MonitorService.start(this)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result -> handleCall(call, result) }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    eventSink = sink
                    registerBatteryStream()
                    sink?.success(BatterySnapshot.current(this@MainActivity).toJson().toString())
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    unregisterBatteryStream()
                }
            }
        )
    }

    private fun registerBatteryStream() {
        if (batteryReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action == Intent.ACTION_BATTERY_CHANGED) {
                    eventSink?.success(BatterySnapshot.current(this@MainActivity).toJson().toString())
                }
            }
        }
        batteryReceiver = receiver
        try {
            ContextCompat.registerReceiver(
                this, receiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED), ContextCompat.RECEIVER_NOT_EXPORTED
            )
        } catch (_: Exception) {
        }
    }

    private fun unregisterBatteryStream() {
        batteryReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        batteryReceiver = null
    }

    override fun onDestroy() {
        unregisterBatteryStream()
        channel?.setMethodCallHandler(null)
        super.onDestroy()
    }

    // ------------------------------------------------------------ method calls

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        val store = SettingsStore(this)
        val db = AppDatabase.get(this)
        try {
            when (call.method) {
                "getSnapshot" -> result.success(BatterySnapshot.current(this).toJson().toString())

                "getSettings" -> result.success(store.getAll().toString())

                "saveSettings" -> {
                    val json = JSONObject(call.arguments as String)
                    val wasEnabled = store.getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)
                    store.saveAll(json)
                    val nowEnabled = store.getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)
                    when {
                        nowEnabled && !wasEnabled -> MonitorService.start(this)
                        !nowEnabled && wasEnabled -> MonitorService.stop(this)
                        nowEnabled -> MonitorService.refresh(this)
                    }
                    result.success(store.getAll().toString())
                }

                "getLogs" -> {
                    val limit = (call.arguments as? Number)?.toInt() ?: 3000
                    result.success(logsToJsonArray(db.logs(limit)).toString())
                }

                "clearLogs" -> {
                    db.clearLogs()
                    result.success(true)
                }

                "getAlarms" -> result.success(alarmsToJsonArray(db.alarms()).toString())

                "saveAlarm" -> {
                    val json = JSONObject(call.arguments as String)
                    val id = db.saveAlarm(json)
                    AlarmEngine.initializeLatch(this, id)
                    MonitorService.refresh(this)
                    result.success(id)
                }

                "deleteAlarm" -> {
                    val id = (call.arguments as Number).toLong()
                    db.deleteAlarm(id)
                    AlarmEngine.stop(this, id)
                    AlarmEngine.forgetLatch(this, id)
                    result.success(true)
                }

                "getActiveAlarms" -> {
                    val arr = org.json.JSONArray()
                    for (a in AlarmEngine.activeAlarms(this)) arr.put(a)
                    result.success(arr.toString())
                }

                "getLastAlarmEvent" -> result.success(AlarmEngine.lastEvent(this)?.toString() ?: "")
                "clearLastAlarmEvent" -> {
                    AlarmEngine.clearLastEvent(this)
                    result.success(true)
                }

                "testAlarm" -> {
                    val json = JSONObject(call.arguments as String)
                    val style = json.optString("style", "notify")
                    val sound = json.optString("sound", "alarm")
                    val vibrate = json.optBoolean("vibrate", true)
                    val title = json.optString("title", "Test alarm")
                    val text = json.optString("text", "This is how a BatteryBot alert looks and sounds.")
                    AlarmEngine.fire(
                        this, title, text, style, sound, vibrate, 0L, isTest = true, loopMs = 8000L
                    )
                    result.success(true)
                }

                "stopAlarm" -> {
                    AlarmEngine.stop(this, (call.arguments as Number).toLong())
                    result.success(true)
                }

                "stopAllAlarms" -> {
                    AlarmEngine.stopAll(this)
                    result.success(true)
                }

                "ensureNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                        ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(true)
                    } else {
                        store.putBoolean(SettingsStore.KEY_NOTIFICATION_ASKED, true)
                        pendingPermissionResult = result
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS)
                    }
                }

                "notificationsEnabled" -> result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())

                "openNotificationSettings" -> {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    try {
                        startActivity(intent)
                    } catch (_: Exception) {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    }
                    result.success(true)
                }

                "openBatteryUse" -> {
                    try {
                        startActivity(Intent(Intent.ACTION_POWER_USAGE_SUMMARY))
                    } catch (_: Exception) {
                        startActivity(Intent(Settings.ACTION_SETTINGS))
                    }
                    result.success(true)
                }

                "isIgnoringBatteryOptimizations" -> {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isIgnoringBatteryOptimizations(packageName))
                }

                "requestIgnoreBatteryOptimizations" -> {
                    try {
                        startActivity(
                            Intent(
                                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName")
                            )
                        )
                    } catch (_: Exception) {
                        try {
                            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        } catch (_: Exception) {
                        }
                    }
                    result.success(true)
                }

                "isServiceRunning" -> result.success(isMonitorRunning())

                "getAppInfo" -> {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    val o = JSONObject()
                    o.put("versionName", info.versionName ?: "")
                    o.put("versionCode", if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else @Suppress("DEPRECATION") info.versionCode.toLong())
                    o.put("packageName", packageName)
                    o.put("sdkInt", Build.VERSION.SDK_INT)
                    o.put("device", "${Build.MANUFACTURER} ${Build.MODEL}")
                    result.success(o.toString())
                }

                "writeFile" -> {
                    val o = JSONObject(call.arguments as String)
                    val file = writeExport(o.optString("fileName", "batterybot.txt"), o.optString("content", ""))
                    result.success(file.absolutePath)
                }

                "shareFile" -> {
                    val o = JSONObject(call.arguments as String)
                    val file = writeExport(o.optString("fileName", "batterybot.txt"), o.optString("content", ""))
                    val mime = o.optString("mime", "text/plain")
                    val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = mime
                        putExtra(Intent.EXTRA_STREAM, uri)
                        putExtra(Intent.EXTRA_SUBJECT, o.optString("subject", "BatteryBot Pro"))
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    try {
                        startActivity(Intent.createChooser(send, getString(R.string.share_file_title)))
                        result.success(file.absolutePath)
                    } catch (_: Exception) {
                        result.success(file.absolutePath)
                    }
                }

                "requestPinWidget" -> {
                    val which = call.arguments as? String ?: "full"
                    val cls = if (which == "circle") CircleWidgetProvider::class.java else FullWidgetProvider::class.java
                    val mgr = AppWidgetManager.getInstance(this)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && mgr.isRequestPinAppWidgetSupported) {
                        val launched = mgr.requestPinAppWidget(ComponentName(this, cls), null, null)
                        result.success(launched)
                    } else {
                        result.success(false)
                    }
                }

                "log" -> {
                    val o = JSONObject(call.arguments as String)
                    Log.i("BBOT", o.optString("message", ""))
                    result.success(null)
                }

                "saveE2eShot" -> {
                    // Writes an in-app rendered frame for the emulator test harness
                    // to pull through `adb exec-out run-as`.
                    val o = JSONObject(call.arguments as String)
                    val rawName = o.optString("name", "shot")
                    val safeName = rawName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                    val dir = File(cacheDir, "e2e_shots")
                    if (!dir.exists()) dir.mkdirs()
                    val bytes = android.util.Base64.decode(o.optString("png", ""), android.util.Base64.DEFAULT)
                    val file = File(dir, if (safeName.endsWith(".png")) safeName else "$safeName.png")
                    file.writeBytes(bytes)
                    Log.i("BBOT", "E2E:SHOT_SAVED:$safeName")
                    result.success(file.absolutePath)
                }

                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            Log.e("BatteryBot", "channel error in ${call.method}", e)
            result.error("native_error", e.message ?: e.toString(), null)
        }
    }

    private fun isMonitorRunning(): Boolean {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        @Suppress("DEPRECATION")
        val services = am.getRunningServices(80)
        return services.any { it.service.className == MonitorService::class.java.name }
    }

    private fun writeExport(fileName: String, content: String): File {
        val dir = File(cacheDir, "exports")
        if (!dir.exists()) dir.mkdirs()
        val safeName = fileName.replace(Regex("[^A-Za-z0-9._-]"), "_")
        val file = File(dir, safeName)
        file.writeText(content, Charsets.UTF_8)
        return file
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    companion object {
        const val METHOD_CHANNEL = "batterybot/native"
        const val EVENT_CHANNEL = "batterybot/battery"
        const val REQ_NOTIFICATIONS = 9001
    }
}
