package com.darshancomputing.BatteryIndicatorPro

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Handles Stop / Dismiss actions from alarm notifications. */
class AlarmActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_STOP_ALARM -> {
                val slot = intent.getLongExtra("alarmId", -1L)
                if (slot >= 0L) AlarmEngine.stop(context, slot) else AlarmEngine.stopAll(context)
            }
            ACTION_DISMISS -> {
                val notifId = intent.getIntExtra("notifId", 0)
                if (notifId != 0) {
                    val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(notifId)
                }
            }
        }
    }

    companion object {
        const val ACTION_STOP_ALARM = "com.darshancomputing.BatteryIndicatorPro.action.STOP_RINGING_ALARM"
        const val ACTION_DISMISS = "com.darshancomputing.BatteryIndicatorPro.action.DISMISS_ALERT"
    }
}

/** Restarts the monitor after a reboot or an app update. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED && action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        val store = SettingsStore(context)
        if (!store.getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)) return
        val mode = store.getString(SettingsStore.KEY_START_AT_BOOT, "always") ?: "always"
        val shouldStart = when (mode) {
            "always" -> true
            "never" -> false
            else -> store.getBoolean(SettingsStore.RT_MONITOR_ACTIVE, false)
        }
        if (shouldStart) MonitorService.start(context)
    }
}
