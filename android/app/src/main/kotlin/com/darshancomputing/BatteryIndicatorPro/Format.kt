package com.darshancomputing.BatteryIndicatorPro

import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

object Formats {
    fun celsiusToFahrenheit(c: Double): Double = c * 9.0 / 5.0 + 32.0

    fun tempNumber(c: Double, unit: String): String {
        val value = if (unit == "f") celsiusToFahrenheit(c) else c
        return String.format(Locale.US, "%.1f", value)
    }

    fun temp(c: Double, unit: String): String = "${tempNumber(c, unit)}°${if (unit == "f") "F" else "C"}"

    fun tempAlarm(c: Double, unit: String): String {
        val value = if (unit == "f") celsiusToFahrenheit(c) else c
        val rounded = value.roundToInt()
        val text = if (abs(value - rounded) < 0.05) rounded.toString() else String.format(Locale.US, "%.1f", value)
        return "$text°${if (unit == "f") "F" else "C"}"
    }

    fun voltage(mv: Int): String = String.format(Locale.US, "%.2f V", mv / 1000.0)

    fun thresholdNumber(value: Double): String {
        val rounded = value.roundToInt()
        return if (abs(value - rounded) < 0.01) rounded.toString() else String.format(Locale.US, "%.1f", value)
    }

    /** "1 hr, 12 min" / "42 min" style duration from milliseconds. */
    fun durationShort(ms: Long): String {
        if (ms <= 0) return "0 min"
        val totalMinutes = Math.round(ms / 60000.0)
        if (totalMinutes < 1) return "< 1 min"
        val days = totalMinutes / (60 * 24)
        val hours = (totalMinutes % (60 * 24)) / 60
        val minutes = totalMinutes % 60
        return when {
            days > 0 -> if (hours > 0) "${days}d ${hours}h" else "${days}d"
            hours > 0 -> if (minutes > 0) "${hours}h ${minutes}m" else "${hours}h"
            else -> "${minutes}m"
        }
    }

    /** Notification time-remaining line in condensed / normal / verbose style. */
    fun remainingLine(ms: Long, charged: Boolean, verbosity: String): String {
        val suffix = if (charged) " until charged" else " left"
        if (ms <= 0) return if (charged) "Finishing charge" else "Battery empty"
        val totalMinutes = Math.max(1L, Math.round(ms / 60000.0))
        val days = totalMinutes / (60 * 24)
        val hours = (totalMinutes % (60 * 24)) / 60
        val minutes = totalMinutes % 60
        if (days > 0) {
            val h = if (minutes >= 30) hours + 1 else hours
            return if (h > 0) "${days}d ${h}h$suffix" else "${days}d$suffix"
        }
        if (hours > 0) {
            val hUnit = if (hours == 1L) "hour" else "hours"
            val mUnit = if (minutes == 1L) "minute" else "minutes"
            return when (verbosity) {
                "condensed" -> "${hours}h ${minutes}m$suffix"
                "verbose" -> "$hours $hUnit, $minutes $mUnit$suffix"
                else -> "$hours ${if (hours == 1L) "hr" else "hrs"}, $minutes ${if (minutes == 1L) "min" else "mins"}$suffix"
            }
        }
        val mUnit = if (totalMinutes == 1L) "minute" else "minutes"
        return when (verbosity) {
            "condensed" -> "${totalMinutes}m$suffix"
            else -> "$totalMinutes $mUnit$suffix"
        }
    }

    fun clockTime(ts: Long): String {
        val cal = java.util.Calendar.getInstance()
        cal.timeInMillis = ts
        return String.format(Locale.US, "%02d:%02d", cal.get(java.util.Calendar.HOUR_OF_DAY), cal.get(java.util.Calendar.MINUTE))
    }

    fun statusDurationPhrase(category: String, sinceTs: Long, now: Long): String {
        val label = when (category) {
            "charging" -> "Charging"
            "full" -> "Fully charged"
            "unplugged" -> "Unplugged"
            "plugged" -> "Plugged in"
            else -> "Discharging"
        }
        val elapsed = now - sinceTs
        return if (elapsed < 60 * 60 * 1000L) {
            "$label since ${clockTime(sinceTs)}"
        } else {
            "$label for ${durationShort(elapsed)}"
        }
    }

    fun statusCategory(snap: BatterySnapshot): String = when {
        snap.charging -> "charging"
        snap.full -> "full"
        snap.pluggedIn -> "plugged"
        snap.status == android.os.BatteryManager.BATTERY_STATUS_DISCHARGING -> "unplugged"
        else -> "plugged"
    }
}
