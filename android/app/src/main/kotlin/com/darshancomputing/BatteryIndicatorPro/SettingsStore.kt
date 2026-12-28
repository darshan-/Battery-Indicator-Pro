package com.darshancomputing.BatteryIndicatorPro

import android.content.Context
import org.json.JSONObject

/**
 * All user preferences live in one SharedPreferences file so the UI process
 * and the background monitor read and write the same values.
 */
class SettingsStore(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun getString(key: String, default: String? = null): String? = prefs.getString(key, default)
    fun getBoolean(key: String, default: Boolean = false): Boolean = prefs.getBoolean(key, default)
    fun getInt(key: String, default: Int = 0): Int = prefs.getInt(key, default)
    fun getLong(key: String, default: Long = 0L): Long = prefs.getLong(key, default)
    fun getFloat(key: String, default: Float = 0f): Float = prefs.getFloat(key, default)

    fun putString(key: String, value: String?) {
        prefs.edit().putString(key, value).apply()
    }

    fun putBoolean(key: String, value: Boolean) {
        prefs.edit().putBoolean(key, value).apply()
    }

    fun putLong(key: String, value: Long) {
        prefs.edit().putLong(key, value).apply()
    }

    fun remove(key: String) {
        prefs.edit().remove(key).apply()
    }

    /** The configuration object shared with the Flutter UI. */
    fun getAll(): JSONObject {
        val o = JSONObject()
        for ((key, default) in DEFAULTS) {
            when (default) {
                is Boolean -> o.put(key, prefs.getBoolean(key, default))
                is Int -> o.put(key, prefs.getInt(key, default))
                is Long -> o.put(key, prefs.getLong(key, default))
                is Float -> o.put(key, prefs.getFloat(key, default))
                else -> o.put(key, prefs.getString(key, default.toString()))
            }
        }
        return o
    }

    fun saveAll(json: JSONObject) {
        val editor = prefs.edit()
        for ((key, default) in DEFAULTS) {
            if (!json.has(key)) continue
            when (default) {
                is Boolean -> editor.putBoolean(key, json.optBoolean(key, default))
                is Int -> editor.putInt(key, json.optInt(key, default))
                is Long -> editor.putLong(key, json.optLong(key, default))
                is Float -> editor.putFloat(key, json.optDouble(key, default.toDouble()).toFloat())
                else -> editor.putString(key, json.optString(key, default.toString()))
            }
        }
        editor.apply()
    }

    companion object {
        const val PREFS = "batterybot_prefs"
        const val KEY_MONITOR_ENABLED = "monitorEnabled"
        const val KEY_TOP_LINE = "topLine"
        const val KEY_BOTTOM_LINE = "bottomLine"
        const val KEY_VERBOSITY = "verbosity"
        const val KEY_ICON_STYLE = "iconStyle"
        const val KEY_INDICATE_CHARGING = "indicateCharging"
        const val KEY_LOGGING_ENABLED = "loggingEnabled"
        const val KEY_MAX_LOG_AGE_DAYS = "maxLogAgeDays"
        const val KEY_TEMP_UNIT = "tempUnit"
        const val KEY_START_AT_BOOT = "startAtBoot"
        const val KEY_ALARM_STYLE = "defaultAlarmStyle"
        const val KEY_ALARM_SOUND = "defaultAlarmSound"
        const val KEY_ALARM_VIBRATE = "defaultAlarmVibrate"
        const val KEY_PREDICTION_TYPE = "predictionType"
        const val KEY_THEME = "theme"
        const val KEY_NOTIFICATION_ASKED = "notificationAsked"

        // Runtime keys written by the monitor (never overwritten by saveAll).
        const val RT_LAST_SNAPSHOT = "rt_last_snapshot"
        const val RT_ETA = "rt_eta_text"
        const val RT_ETA_UNTIL = "rt_eta_until"
        const val RT_STATUS_CATEGORY = "rt_status_category"
        const val RT_STATUS_SINCE = "rt_status_since"
        const val RT_LATCH = "rt_alarm_latch"
        const val RT_LAST_ALARM_EVENT = "rt_last_alarm_event"
        const val RT_ACTIVE_ALARMS = "rt_active_alarms"
        const val RT_MONITOR_ACTIVE = "rt_monitor_active"
        const val RT_SERVICE_RUNNING = "rt_service_running"

        val DEFAULTS: LinkedHashMap<String, Any> = linkedMapOf(
            KEY_THEME to "system",
            KEY_TEMP_UNIT to "c",
            KEY_MONITOR_ENABLED to true,
            KEY_TOP_LINE to "remaining",
            KEY_BOTTOM_LINE to "vitals",
            KEY_VERBOSITY to "normal",
            KEY_ICON_STYLE to "plain",
            KEY_INDICATE_CHARGING to true,
            KEY_LOGGING_ENABLED to true,
            KEY_MAX_LOG_AGE_DAYS to 28,
            KEY_PREDICTION_TYPE to "auto",
            KEY_START_AT_BOOT to "always",
            KEY_ALARM_STYLE to "notify",
            KEY_ALARM_SOUND to "alarm",
            KEY_ALARM_VIBRATE to true,
            KEY_NOTIFICATION_ASKED to false,
        )
    }
}
