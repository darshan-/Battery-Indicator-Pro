package com.darshancomputing.BatteryIndicatorPro

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import org.json.JSONObject
import kotlin.math.roundToInt

/**
 * A single reading of the battery, parsed from the sticky
 * ACTION_BATTERY_CHANGED broadcast plus BatteryManager properties.
 */
data class BatterySnapshot(
    val percent: Int,
    val level: Int,
    val scale: Int,
    val status: Int,
    val plugged: Int,
    val tempC: Double,
    val voltageMv: Int,
    val health: Int,
    val technology: String,
    val currentMa: Int?,
    val chargeMah: Int?,
    val present: Boolean,
    val timestamp: Long,
) {
    val charging: Boolean get() = status == BatteryManager.BATTERY_STATUS_CHARGING
    val full: Boolean get() = status == BatteryManager.BATTERY_STATUS_FULL
    val pluggedIn: Boolean get() = plugged != 0

    fun statusLabel(): String = when (status) {
        BatteryManager.BATTERY_STATUS_CHARGING -> "Charging"
        BatteryManager.BATTERY_STATUS_DISCHARGING -> "Discharging"
        BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "Not charging"
        BatteryManager.BATTERY_STATUS_FULL -> "Fully charged"
        else -> "Unknown"
    }

    /** Compact status label used on home screen widgets. */
    fun widgetStateLabel(): String = when {
        charging -> "Charging"
        full -> "Full"
        pluggedIn -> "Plugged in"
        status == BatteryManager.BATTERY_STATUS_DISCHARGING -> "On battery"
        else -> "Battery"
    }

    fun pluggedLabel(): String = when (plugged) {
        BatteryManager.BATTERY_PLUGGED_AC -> "AC"
        BatteryManager.BATTERY_PLUGGED_USB -> "USB"
        BatteryManager.BATTERY_PLUGGED_WIRELESS -> "Wireless"
        BatteryManager.BATTERY_PLUGGED_DOCK -> "Dock"
        else -> "Unplugged"
    }

    fun healthLabel(): String = when (health) {
        BatteryManager.BATTERY_HEALTH_GOOD -> "Good"
        BatteryManager.BATTERY_HEALTH_OVERHEAT -> "Overheat"
        BatteryManager.BATTERY_HEALTH_DEAD -> "Dead"
        BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "Over voltage"
        BatteryManager.BATTERY_HEALTH_COLD -> "Cold"
        BatteryManager.BATTERY_HEALTH_UNSPECIFIED_FAILURE -> "Failure"
        else -> "Unknown"
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("percent", percent)
        put("level", level)
        put("scale", scale)
        put("status", status)
        put("plugged", plugged)
        put("tempC", tempC)
        put("voltageMv", voltageMv)
        put("health", health)
        put("technology", technology)
        put("currentMa", currentMa ?: JSONObject.NULL)
        put("chargeMah", chargeMah ?: JSONObject.NULL)
        put("present", present)
        put("timestamp", timestamp)
    }

    companion object {
        fun fromIntent(intent: Intent?): BatterySnapshot {
            val now = System.currentTimeMillis()
            if (intent == null) {
                return BatterySnapshot(0, 0, 100, 1, 0, 0.0, 0, 1, "", null, null, false, now)
            }
            val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100).coerceAtLeast(1)
            val percent = if (level >= 0) ((level * 100.0) / scale).roundToInt().coerceIn(0, 100) else 0
            val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, BatteryManager.BATTERY_STATUS_UNKNOWN)
            val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)
            val tempC = intent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) / 10.0
            val voltageMv = intent.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0)
            val health = intent.getIntExtra(BatteryManager.EXTRA_HEALTH, BatteryManager.BATTERY_HEALTH_UNKNOWN)
            val technology = intent.getStringExtra(BatteryManager.EXTRA_TECHNOLOGY) ?: ""
            val present = intent.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true)
            return BatterySnapshot(percent, level, scale, status, plugged, tempC, voltageMv, health, technology, null, null, present, now)
        }

        fun fromJson(o: JSONObject): BatterySnapshot = BatterySnapshot(
            percent = o.optInt("percent", 0),
            level = o.optInt("level", 0),
            scale = o.optInt("scale", 100),
            status = o.optInt("status", 1),
            plugged = o.optInt("plugged", 0),
            tempC = o.optDouble("tempC", 0.0),
            voltageMv = o.optInt("voltageMv", 0),
            health = o.optInt("health", 1),
            technology = o.optString("technology", ""),
            currentMa = if (o.isNull("currentMa")) null else o.optInt("currentMa"),
            chargeMah = if (o.isNull("chargeMah")) null else o.optInt("chargeMah"),
            present = o.optBoolean("present", true),
            timestamp = o.optLong("timestamp", System.currentTimeMillis()),
        )

        /** Reads the sticky battery broadcast and augments it with BatteryManager properties. */
        fun current(context: Context): BatterySnapshot {
            val intent = try {
                context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            } catch (e: Exception) {
                null
            }
            val base = fromIntent(intent)
            var currentMa: Int? = null
            var chargeMah: Int? = null
            try {
                val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val raw = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)
                if (raw != Int.MIN_VALUE && raw != 0) {
                    // The platform reports microamperes; some devices report milliamps.
                    // Values with a magnitude above 20 000 are reliably microamps (20 mA+).
                    currentMa = if (kotlin.math.abs(raw) >= 20000) (raw / 1000.0).roundToInt() else raw
                }
                val charge = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER)
                if (charge != Int.MIN_VALUE && charge > 0) {
                    chargeMah = (charge / 1000.0).roundToInt()
                }
            } catch (_: Exception) {
            }
            return base.copy(currentMa = currentMa, chargeMah = chargeMah, timestamp = System.currentTimeMillis())
        }
    }
}
