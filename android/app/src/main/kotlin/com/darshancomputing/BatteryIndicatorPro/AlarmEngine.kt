package com.darshancomputing.BatteryIndicatorPro

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import org.json.JSONArray
import org.json.JSONObject

/**
 * Evaluates threshold alarms and posts/plays their notifications. Looping
 * alarms ("alarm" style) keep playing the alarm tone and vibrating until the
 * user taps Stop, the in-app stop button is used, or five minutes pass.
 */
object AlarmEngine {
    const val STYLE_NOTIFY = "notify"
    const val STYLE_ALARM = "alarm"
    private const val MAX_LOOP_MS = 5 * 60 * 1000L

    private data class Active(
        val id: Long,
        val title: String,
        val text: String,
        val startedAt: Long,
    )

    private val lock = Any()
    private val active = LinkedHashMap<Long, Active>()
    private val players = HashMap<Long, MediaPlayer>()
    private val vibrators = HashMap<Long, Vibrator>()
    private val timeouts = HashMap<Long, Runnable>()
    private val handler = Handler(Looper.getMainLooper())

    // ------------------------------------------------------------ evaluation

    fun evaluate(context: Context, snap: BatterySnapshot, db: AppDatabase, store: SettingsStore) {
        val alarms = db.alarms().filter { it.enabled }
        val oldLatch = try {
            JSONObject(store.getString(SettingsStore.RT_LATCH) ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
        val newLatch = JSONObject()
        val tempUnit = store.getString(SettingsStore.KEY_TEMP_UNIT, "c") ?: "c"
        for (a in alarms) {
            val cond = condition(a, snap)
            val was = oldLatch.optBoolean(a.id.toString(), false)
            newLatch.put(a.id.toString(), cond)
            if (cond && !was) {
                val now = System.currentTimeMillis()
                db.markAlarmTriggered(a.id, now)
                val title = alarmTitle(a, snap, tempUnit)
                val text = "${snap.percent}% · ${snap.statusLabel()}"
                fire(context, title, text, a.style, a.sound, a.vibrate, a.id)
            }
        }
        store.putString(SettingsStore.RT_LATCH, newLatch.toString())
    }

    fun condition(a: AlarmRecord, s: BatterySnapshot): Boolean = when (a.type) {
        "fully_charged" -> s.status == android.os.BatteryManager.BATTERY_STATUS_FULL
        "charge_drops" -> s.percent <= a.threshold
        "charge_rises" -> s.percent >= a.threshold && (s.pluggedIn || s.charging)
        "temp_rises" -> s.tempC >= a.threshold
        "temp_drops" -> s.tempC <= a.threshold
        "health_failure" -> s.health > android.os.BatteryManager.BATTERY_HEALTH_GOOD
        else -> false
    }

    fun alarmTitle(a: AlarmRecord, s: BatterySnapshot, tempUnit: String): String = when (a.type) {
        "fully_charged" -> "Battery is fully charged"
        "charge_drops" -> "Battery charge is below ${Formats.thresholdNumber(a.threshold)}%"
        "charge_rises" -> "Battery charge is above ${Formats.thresholdNumber(a.threshold)}%"
        "temp_rises" -> "Battery temperature is above ${Formats.tempAlarm(a.threshold, tempUnit)}"
        "temp_drops" -> "Battery temperature is below ${Formats.tempAlarm(a.threshold, tempUnit)}"
        "health_failure" -> "Battery health: ${s.healthLabel()}"
        else -> "Battery alert"
    }

    fun initializeLatch(context: Context, id: Long) {
        val store = SettingsStore(context)
        val snap = BatterySnapshot.current(context)
        val latch = try {
            JSONObject(store.getString(SettingsStore.RT_LATCH) ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
        val rec = AppDatabase.get(context).alarms().firstOrNull { it.id == id } ?: return
        latch.put(id.toString(), condition(rec, snap))
        store.putString(SettingsStore.RT_LATCH, latch.toString())
    }

    fun forgetLatch(context: Context, id: Long) {
        val store = SettingsStore(context)
        val latch = try {
            JSONObject(store.getString(SettingsStore.RT_LATCH) ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
        latch.remove(id.toString())
        store.putString(SettingsStore.RT_LATCH, latch.toString())
    }

    // ------------------------------------------------------------- firing

    fun fire(
        context: Context,
        title: String,
        text: String,
        style: String,
        sound: String,
        vibrate: Boolean,
        alarmId: Long,
        isTest: Boolean = false,
        loopMs: Long = MAX_LOOP_MS,
    ) {
        AppNotifications.ensureChannels(context)
        val now = System.currentTimeMillis()
        val store = SettingsStore(context)
        val event = JSONObject().apply {
            put("alarmId", alarmId)
            put("title", title)
            put("text", text)
            put("style", style)
            put("ts", now)
            put("test", isTest)
        }
        store.putString(SettingsStore.RT_LAST_ALARM_EVENT, event.toString())

        if (style == STYLE_ALARM) {
            val slot = if (isTest) 900L else alarmId
            if (!startLooping(context, slot, alarmId, title, text, vibrate, loopMs)) {
                // Ringing failed (for example no alarm tone available): fall back to a normal
                // high-priority alert so the alarm is never silently lost.
                postNotify(context, title, text, sound, vibrate, alarmId, isTest)
            }
        } else {
            postNotify(context, title, text, sound, vibrate, alarmId, isTest)
        }
    }

    private fun postNotify(
        context: Context,
        title: String,
        text: String,
        sound: String,
        vibrate: Boolean,
        alarmId: Long,
        isTest: Boolean,
    ) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notifId = if (isTest) 2900 else 2000 + (alarmId % 500).toInt()
        val channel = AppNotifications.alertChannelId(sound, vibrate)
        val dismiss = AppNotifications.dismissIntent(context, notifId)
        val n = AppNotifications.builder(context, channel)
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(AppNotifications.contentIntent(context))
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, context.getString(R.string.alarm_dismiss), dismiss)
            .build()
        nm.notify(notifId, n)
    }

    private fun startLooping(
        context: Context,
        slot: Long,
        alarmId: Long,
        title: String,
        text: String,
        vibrate: Boolean,
        loopMs: Long,
    ): Boolean {
        synchronized(lock) {
            stopInternal(context, slot, keepNotification = true)
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val notifId = 3000 + (slot % 900).toInt()
            try {
                val uri = AppNotifications.defaultSoundUri(true)
                if (uri != null) {
                    val player = MediaPlayer()
                    player.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    player.setDataSource(context, uri)
                    player.isLooping = true
                    player.setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
                    player.prepare()
                    player.start()
                    players[slot] = player
                }
            } catch (e: Exception) {
                try {
                    players.remove(slot)?.release()
                } catch (_: Exception) {
                }
            }

            val playing = players.containsKey(slot)
            if (!playing && !vibrate) {
                // Nothing can make a sound or vibration: let the caller fall back to a notice.
                nm.cancel(notifId)
                return false
            }

            if (vibrate) {
                try {
                    val vib = defaultVibrator(context)
                    val pattern = longArrayOf(0, 650, 450)
                    vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
                    vibrators[slot] = vib
                } catch (_: Exception) {
                }
            }

            val stop = AppNotifications.stopAlarmIntent(context, slot, 5000 + (slot % 900).toInt())
            val n = AppNotifications.builder(context, AppNotifications.CH_LOOPING)
                .setSmallIcon(R.drawable.ic_stat_alarm)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText("$text\nTap Stop to silence the alarm."))
                .setOngoing(true)
                .setAutoCancel(false)
                .setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_ALARM)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setContentIntent(AppNotifications.contentIntent(context))
                .addAction(android.R.drawable.ic_menu_close_clear_cancel, context.getString(R.string.alarm_stop), stop)
                .build()
            nm.notify(notifId, n)

            val now = System.currentTimeMillis()
            active[slot] = Active(if (slot >= 900) 0L else alarmId, title, text, now)
            persistActive(context)

            val runnable = Runnable {
                synchronized(lock) {
                    if (active.containsKey(slot)) stopInternal(context, slot, keepNotification = false)
                }
            }
            timeouts[slot] = runnable
            handler.postDelayed(runnable, loopMs)
            return true
        }
    }

    private fun defaultVibrator(context: Context): Vibrator =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vm.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }

    // -------------------------------------------------------------- stopping

    fun stop(context: Context, slot: Long) {
        synchronized(lock) {
            stopInternal(context, slot, keepNotification = false)
        }
    }

    fun stopAll(context: Context) {
        synchronized(lock) {
            for (slot in active.keys.toList()) stopInternal(context, slot, keepNotification = false)
        }
    }

    private fun stopInternal(context: Context, slot: Long, keepNotification: Boolean) {
        try {
            players.remove(slot)?.let { p ->
                try {
                    if (p.isPlaying) p.stop()
                } catch (_: Exception) {
                }
                p.release()
            }
            vibrators.remove(slot)?.cancel()
            timeouts.remove(slot)?.let { handler.removeCallbacks(it) }
        } catch (_: Exception) {
        }
        if (active.remove(slot) != null) persistActive(context)
        if (!keepNotification) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(3000 + (slot % 900).toInt())
        }
    }

    private fun persistActive(context: Context) {
        val arr = JSONArray()
        for (a in active.values) {
            arr.put(JSONObject().apply {
                put("alarmId", a.id)
                put("title", a.title)
                put("text", a.text)
                put("startedAt", a.startedAt)
            })
        }
        SettingsStore(context).putString(SettingsStore.RT_ACTIVE_ALARMS, arr.toString())
    }

    /** Currently ringing (looping) alarms. */
    fun activeAlarms(context: Context): List<JSONObject> {
        val arr = try {
            JSONArray(SettingsStore(context).getString(SettingsStore.RT_ACTIVE_ALARMS) ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        val out = ArrayList<JSONObject>()
        for (i in 0 until arr.length()) arr.optJSONObject(i)?.let { out.add(it) }
        return out
    }

    fun lastEvent(context: Context): JSONObject? {
        val raw = SettingsStore(context).getString(SettingsStore.RT_LAST_ALARM_EVENT) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }

    fun clearLastEvent(context: Context) {
        SettingsStore(context).remove(SettingsStore.RT_LAST_ALARM_EVENT)
    }
}
