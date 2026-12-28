package com.darshancomputing.BatteryIndicatorPro

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

/** Notification channels and shared notification helpers. */
object AppNotifications {
    const val CH_MONITOR = "bb_monitor"
    const val CH_LOOPING = "bb_looping"

    fun alertChannelId(sound: String, vibrate: Boolean): String {
        val s = if (sound == "notification") "notify" else "alarm"
        return "bb_alert_${s}_${if (vibrate) "vib" else "quiet"}"
    }

    fun ensureChannels(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val monitor = NotificationChannel(
            CH_MONITOR,
            context.getString(R.string.channel_monitor),
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = context.getString(R.string.channel_monitor_desc)
            setShowBadge(false)
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        nm.createNotificationChannel(monitor)

        val looping = NotificationChannel(
            CH_LOOPING,
            context.getString(R.string.channel_looping),
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = context.getString(R.string.channel_looping_desc)
            setSound(null, null) // the alarm engine plays and loops the tone itself
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setBypassDnd(false)
        }
        nm.createNotificationChannel(looping)

        for (sound in listOf("alarm", "notification")) {
            for (vibrate in listOf(true, false)) {
                val id = alertChannelId(sound, vibrate)
                val isAlarm = sound == "alarm"
                val ch = NotificationChannel(
                    id,
                    context.getString(if (isAlarm) R.string.channel_alerts else R.string.channel_alerts_notify),
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = context.getString(
                        if (isAlarm) R.string.channel_alerts_desc else R.string.channel_alerts_notify_desc
                    )
                    val uri = defaultSoundUri(isAlarm)
                    val attrs = AudioAttributes.Builder()
                        .setUsage(if (isAlarm) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION_EVENT)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                    setSound(uri, attrs)
                    enableVibration(vibrate)
                    if (vibrate) vibrationPattern = longArrayOf(0, 500, 300, 500)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    fun defaultSoundUri(isAlarm: Boolean): android.net.Uri? {
        val kind = if (isAlarm) RingtoneManager.TYPE_ALARM else RingtoneManager.TYPE_NOTIFICATION
        return try {
            RingtoneManager.getDefaultUri(kind) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        } catch (_: Exception) {
            null
        }
    }

    fun openAppIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }

    fun contentIntent(context: Context): PendingIntent =
        PendingIntent.getActivity(
            context,
            100,
            openAppIntent(context),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    fun stopAlarmIntent(context: Context, alarmId: Long, requestCode: Int): PendingIntent {
        val intent = Intent(context, AlarmActionReceiver::class.java).apply {
            action = AlarmActionReceiver.ACTION_STOP_ALARM
            putExtra("alarmId", alarmId)
            putExtra("notifId", 3000 + (alarmId % 500).toInt())
        }
        return PendingIntent.getBroadcast(
            context, requestCode, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun dismissIntent(context: Context, notifId: Int): PendingIntent {
        val intent = Intent(context, AlarmActionReceiver::class.java).apply {
            action = AlarmActionReceiver.ACTION_DISMISS
            putExtra("notifId", notifId)
        }
        return PendingIntent.getBroadcast(
            context, 4000 + (notifId % 1000), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    @Suppress("DEPRECATION")
    fun builder(context: Context, channelId: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            Notification.Builder(context)
        }
}
