package com.darshancomputing.BatteryIndicatorPro

import android.app.Notification
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.content.ContextCompat
import org.json.JSONObject

/**
 * Foreground monitor. It owns the history log, the ongoing notification,
 * home screen widget updates and threshold alarm evaluation, so all of those
 * keep working while the UI is closed.
 */
class MonitorService : Service() {
    private lateinit var settings: SettingsStore
    private lateinit var db: AppDatabase
    private val handler = Handler(Looper.getMainLooper())
    private var receiverRegistered = false
    private var lastSnapshot: BatterySnapshot? = null
    private var lastLoggedKey: String? = null

    private val batteryReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_BATTERY_CHANGED) {
                handleSnapshot(BatterySnapshot.current(this@MonitorService))
            }
        }
    }

    private val minuteTick = object : Runnable {
        override fun run() {
            try {
                handleSnapshot(BatterySnapshot.current(this@MonitorService), refreshOnly = true)
            } catch (_: Exception) {
            }
            handler.postDelayed(this, 60_000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        settings = SettingsStore(this)
        db = AppDatabase.get(this)
        AppNotifications.ensureChannels(this)
        registerBatteryReceiver()
        lastLoggedKey = null
    }

    private fun registerBatteryReceiver() {
        if (receiverRegistered) return
        try {
            ContextCompat.registerReceiver(
                this,
                batteryReceiver,
                IntentFilter(Intent.ACTION_BATTERY_CHANGED),
                ContextCompat.RECEIVER_NOT_EXPORTED
            )
            receiverRegistered = true
        } catch (_: Exception) {
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_STOP) {
            settings.putBoolean(SettingsStore.RT_MONITOR_ACTIVE, false)
            shutdown()
            return START_NOT_STICKY
        }
        if (action == ACTION_STOP_ALARM) {
            val slot = intent.getLongExtra("alarmId", -1L)
            if (slot >= 0) AlarmEngine.stop(this, slot)
            if (!settings.getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)) {
                shutdown()
                return START_NOT_STICKY
            }
        }
        if (!settings.getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)) {
            shutdown()
            return START_NOT_STICKY
        }

        val snap = BatterySnapshot.current(this)
        lastSnapshot = snap
        // Must enter the foreground within a few seconds of startForegroundService.
        try {
            val notif = buildMonitorNotification(snap, estimate(snap))
            startForegroundCompat(notif)
        } catch (_: Exception) {
        }
        settings.putBoolean(SettingsStore.RT_SERVICE_RUNNING, true)
        settings.putBoolean(SettingsStore.RT_MONITOR_ACTIVE, true)
        pruneOldLogs(snap)
        handleSnapshot(snap, isStart = action == ACTION_START || action == null)
        if (action == ACTION_REFRESH || action == ACTION_START) {
            handler.removeCallbacks(minuteTick)
            handler.postDelayed(minuteTick, 60_000L)
        }
        return START_STICKY
    }

    private fun startForegroundCompat(n: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    private fun handleSnapshot(snap: BatterySnapshot, isStart: Boolean = false, refreshOnly: Boolean = false) {
        val now = snap.timestamp
        val prev = lastSnapshot
        lastSnapshot = snap
        settings.putString(SettingsStore.RT_LAST_SNAPSHOT, snap.toJson().toString())

        // Track how long the current status has been held.
        val category = Formats.statusCategory(snap)
        val prevCategory = settings.getString(SettingsStore.RT_STATUS_CATEGORY)
        if (prevCategory != category || settings.getLong(SettingsStore.RT_STATUS_SINCE, 0L) <= 0L) {
            settings.putString(SettingsStore.RT_STATUS_CATEGORY, category)
            settings.putLong(SettingsStore.RT_STATUS_SINCE, now)
        }

        // History logging: one row per level or status change.
        if (!refreshOnly && settings.getBoolean(SettingsStore.KEY_LOGGING_ENABLED, true)) {
            val last = db.lastLog()
            val changed = last == null ||
                last.level != snap.percent ||
                last.status != snap.status ||
                last.plugged != snap.plugged
            val key = "${snap.percent}:${snap.status}:${snap.plugged}:${last?.id ?: -1}"
            if (changed && key != lastLoggedKey) {
                lastLoggedKey = key
                db.insertLog(snap)
                db.trimLogs(8000)
                if (prev != null && !prev.charging && snap.charging) pruneOldLogs(snap)
            }
        }

        val est = estimate(snap)
        val etaText = formatEtaLine(snap, est)
        settings.putString(SettingsStore.RT_ETA, etaText ?: "")
        settings.putString(SettingsStore.RT_ETA_UNTIL, if (est.charged) "charged" else if (est.ms != null) "drained" else "")

        try {
            val notif = buildMonitorNotification(snap, est)
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIF_ID, notif)
        } catch (_: Exception) {
        }

        if (!refreshOnly) {
            try {
                AlarmEngine.evaluate(this, snap, db, settings)
            } catch (_: Exception) {
            }
        }
        try {
            Widgets.updateAll(this, snap, widgetEta(snap, est))
        } catch (_: Exception) {
        }
    }

    // ------------------------------------------------------------- estimates

    private data class Eta(val ms: Long?, val charged: Boolean)

    private fun estimate(snap: BatterySnapshot): Eta {
        val now = System.currentTimeMillis()
        if (snap.charging) {
            var msPerPct = when (snap.plugged) {
                android.os.BatteryManager.BATTERY_PLUGGED_USB -> 216_000.0
                android.os.BatteryManager.BATTERY_PLUGGED_WIRELESS -> 144_000.0
                else -> 108_000.0
            }
            val logs = db.recentLogs(now - 12 * 3600_000L)
            var startIdx = -1
            for (i in logs.indices.reversed()) {
                if (logs[i].status == android.os.BatteryManager.BATTERY_STATUS_CHARGING) {
                    startIdx = i
                } else if (startIdx != -1) {
                    break
                }
            }
            if (startIdx >= 0) {
                val start = logs[startIdx]
                val gained = snap.percent - start.level
                val elapsed = now - start.ts
                if (gained >= 3 && elapsed > 60_000) {
                    msPerPct = (elapsed.toDouble() / gained).coerceIn(20_000.0, 1_800_000.0)
                }
            }
            if (snap.percent >= 100) return Eta(0L, true)
            return Eta(((101 - snap.percent) * msPerPct).toLong(), true)
        }
        if (snap.status == android.os.BatteryManager.BATTERY_STATUS_FULL) return Eta(null, false)
        if (snap.status == android.os.BatteryManager.BATTERY_STATUS_CHARGING) return Eta(null, true)
        if (snap.pluggedIn) return Eta(null, false)

        var msPerPct = 864_000.0
        val logs = db.recentLogs(now - 48 * 3600_000L)
        var startIdx = -1
        for (i in logs.indices.reversed()) {
            val st = logs[i].status
            if (st != android.os.BatteryManager.BATTERY_STATUS_CHARGING &&
                st != android.os.BatteryManager.BATTERY_STATUS_FULL
            ) {
                startIdx = i
            } else if (startIdx != -1) {
                break
            }
        }
        if (startIdx >= 0) {
            val start = logs[startIdx]
            val dropped = start.level - snap.percent
            val elapsed = now - start.ts
            if (dropped >= 3 && elapsed > 60_000) {
                msPerPct = (elapsed.toDouble() / dropped).coerceIn(60_000.0, 3_600_000.0)
            }
        }
        return Eta((snap.percent * msPerPct).toLong(), false)
    }

    private fun formatEtaLine(snap: BatterySnapshot, est: Eta): String? {
        if (snap.status == android.os.BatteryManager.BATTERY_STATUS_FULL) return null
        val ms = est.ms ?: return null
        val verbosity = settings.getString(SettingsStore.KEY_VERBOSITY, "normal") ?: "normal"
        if (ms <= 0L && est.charged) return "Finishing charge"
        return Formats.remainingLine(ms, est.charged, verbosity)
    }

    private fun widgetEta(snap: BatterySnapshot, est: Eta): String {
        if (snap.status == android.os.BatteryManager.BATTERY_STATUS_FULL) return "Fully charged"
        val ms = est.ms ?: return ""
        if (est.charged) return "${Formats.durationShort(ms)} to full"
        return "${Formats.durationShort(ms)} left"
    }

    private fun lineFor(key: String, fallback: String, snap: BatterySnapshot, est: Eta): String {
        val choice = settings.getString(key, fallback) ?: fallback
        return when (choice) {
            "remaining" -> formatEtaLine(snap, est) ?: if (snap.status == android.os.BatteryManager.BATTERY_STATUS_FULL) "Fully charged" else snap.statusLabel()
            "vitals" -> {
                val unit = settings.getString(SettingsStore.KEY_TEMP_UNIT, "c") ?: "c"
                val parts = ArrayList<String>()
                parts.add(snap.healthLabel())
                parts.add(Formats.temp(snap.tempC, unit))
                if (snap.voltageMv > 0) parts.add(Formats.voltage(snap.voltageMv))
                parts.joinToString(" · ")
            }
            "statusDuration" -> Formats.statusDurationPhrase(
                Formats.statusCategory(snap),
                settings.getLong(SettingsStore.RT_STATUS_SINCE, System.currentTimeMillis()),
                System.currentTimeMillis()
            )
            else -> ""
        }
    }

    private fun buildMonitorNotification(snap: BatterySnapshot, est: Eta): Notification {
        val top = lineFor(SettingsStore.KEY_TOP_LINE, "remaining", snap, est)
        val bottom = lineFor(SettingsStore.KEY_BOTTOM_LINE, "vitals", snap, est)
        val title = "${snap.percent}% · ${snap.statusLabel()}"
        val lines = listOf(top, bottom).filter { it.isNotBlank() }.joinToString("\n")
        val big = lines.ifBlank { snap.statusLabel() }
        val b = AppNotifications.builder(this, AppNotifications.CH_MONITOR)
            .setSmallIcon(iconFor(snap))
            .setLargeIcon(NotificationArt.largeIcon(this, snap.percent))
            .setContentTitle(title)
            .setContentText(lines.ifBlank { snap.statusLabel() }.lineSequence().first())
            .setStyle(Notification.BigTextStyle().bigText(big))
            .setProgress(100, snap.percent, false)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_STATUS)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(AppNotifications.contentIntent(this))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return b.build()
    }

    private fun iconFor(snap: BatterySnapshot): Int {
        val style = when (settings.getString(SettingsStore.KEY_ICON_STYLE, "plain")) {
            "compact", "battery" -> settings.getString(SettingsStore.KEY_ICON_STYLE, "plain")!!
            else -> "plain"
        }
        val charging = snap.charging && settings.getBoolean(SettingsStore.KEY_INDICATE_CHARGING, true)
        val suffix = if (charging) "_chg" else ""
        val name = "ic_stat_${style}${suffix}_${snap.percent.coerceIn(0, 100)}"
        val id = resources.getIdentifier(name, "drawable", packageName)
        return if (id != 0) id else R.drawable.ic_stat_generic
    }

    private fun pruneOldLogs(snap: BatterySnapshot) {
        val days = settings.getInt(SettingsStore.KEY_MAX_LOG_AGE_DAYS, 28).coerceAtLeast(1)
        val cutoff = System.currentTimeMillis() - days * 24L * 3600_000L
        try {
            db.pruneLogsOlderThan(cutoff)
        } catch (_: Exception) {
        }
    }

    private fun shutdown() {
        handler.removeCallbacks(minuteTick)
        AlarmEngine.stopAll(this)
        settings.putBoolean(SettingsStore.RT_SERVICE_RUNNING, false)
        try {
            unregisterReceiver()
        } catch (_: Exception) {
        }
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun unregisterReceiver() {
        if (receiverRegistered) {
            try {
                unregisterReceiver(batteryReceiver)
            } catch (_: Exception) {
            }
            receiverRegistered = false
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(minuteTick)
        unregisterReceiver()
        settings.putBoolean(SettingsStore.RT_SERVICE_RUNNING, false)
        super.onDestroy()
    }

    companion object {
        const val NOTIF_ID = 1001
        const val ACTION_START = "com.darshancomputing.BatteryIndicatorPro.action.START_MONITOR"
        const val ACTION_STOP = "com.darshancomputing.BatteryIndicatorPro.action.STOP_MONITOR"
        const val ACTION_REFRESH = "com.darshancomputing.BatteryIndicatorPro.action.REFRESH_MONITOR"
        const val ACTION_STOP_ALARM = "com.darshancomputing.BatteryIndicatorPro.action.STOP_ALARM"

        fun start(context: Context) {
            try {
                val intent = Intent(context, MonitorService::class.java).setAction(ACTION_START)
                context.startForegroundService(intent)
            } catch (_: Exception) {
            }
        }

        fun stop(context: Context) {
            try {
                context.startService(Intent(context, MonitorService::class.java).setAction(ACTION_STOP))
            } catch (_: Exception) {
            }
        }

        fun refresh(context: Context) {
            try {
                val intent = Intent(context, MonitorService::class.java).setAction(ACTION_REFRESH)
                if (SettingsStore(context).getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)) {
                    context.startForegroundService(intent)
                }
            } catch (_: Exception) {
            }
        }
    }
}
