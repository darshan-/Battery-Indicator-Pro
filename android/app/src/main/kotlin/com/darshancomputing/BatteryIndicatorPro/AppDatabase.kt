package com.darshancomputing.BatteryIndicatorPro

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONArray
import org.json.JSONObject

data class AlarmRecord(
    val id: Long,
    val enabled: Boolean,
    val type: String,
    val threshold: Double,
    val sound: String,
    val vibrate: Boolean,
    val style: String,
    val createdAt: Long,
    val lastTriggered: Long,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("enabled", enabled)
        put("type", type)
        put("threshold", threshold)
        put("sound", sound)
        put("vibrate", vibrate)
        put("style", style)
        put("createdAt", createdAt)
        put("lastTriggered", lastTriggered)
    }
}

data class LogRow(
    val id: Long,
    val ts: Long,
    val level: Int,
    val status: Int,
    val plugged: Int,
    val tempC: Double,
    val voltageMv: Int,
    val currentMa: Int?,
    val health: Int,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("ts", ts)
        put("level", level)
        put("status", status)
        put("plugged", plugged)
        put("tempC", tempC)
        put("voltageMv", voltageMv)
        put("currentMa", currentMa ?: JSONObject.NULL)
        put("health", health)
    }
}

/**
 * On-device storage for the battery history log and alarms. Both the
 * background monitor and the UI (through MethodChannel calls) use this single
 * synchronized helper, so the database schema has one owner.
 */
class AppDatabase private constructor(context: Context) :
    SQLiteOpenHelper(context.applicationContext, DB_NAME, null, DB_VERSION) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE logs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                ts INTEGER NOT NULL,
                level INTEGER NOT NULL,
                status INTEGER NOT NULL,
                plugged INTEGER NOT NULL,
                temp REAL NOT NULL,
                voltage INTEGER NOT NULL,
                current INTEGER,
                health INTEGER NOT NULL
            )
            """.trimIndent()
        )
        db.execSQL("CREATE INDEX idx_logs_ts ON logs(ts)")
        db.execSQL(
            """
            CREATE TABLE alarms (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                enabled INTEGER NOT NULL DEFAULT 1,
                type TEXT NOT NULL,
                threshold REAL NOT NULL DEFAULT 0,
                sound TEXT NOT NULL DEFAULT 'alarm',
                vibrate INTEGER NOT NULL DEFAULT 1,
                style TEXT NOT NULL DEFAULT 'notify',
                created_at INTEGER NOT NULL,
                last_triggered INTEGER NOT NULL DEFAULT 0
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Version 1 is the first schema shipped with the rebuilt app.
    }

    // ------------------------------------------------------------------ logs

    @Synchronized
    fun insertLog(snapshot: BatterySnapshot) {
        val values = ContentValues().apply {
            put("ts", snapshot.timestamp)
            put("level", snapshot.percent)
            put("status", snapshot.status)
            put("plugged", snapshot.plugged)
            put("temp", snapshot.tempC)
            put("voltage", snapshot.voltageMv)
            if (snapshot.currentMa != null) put("current", snapshot.currentMa) else putNull("current")
            put("health", snapshot.health)
        }
        writableDatabase.insert("logs", null, values)
    }

    @Synchronized
    fun logs(limit: Int = 3000): List<LogRow> {
        val out = ArrayList<LogRow>()
        val c = readableDatabase.query(
            "logs", null, null, null, null, null, "ts DESC, id DESC", limit.toString()
        )
        c.use {
            while (it.moveToNext()) out.add(rowFromCursor(it))
        }
        return out
    }

    @Synchronized
    fun recentLogs(cutoffTs: Long): List<LogRow> {
        val out = ArrayList<LogRow>()
        val c = readableDatabase.query(
            "logs", null, "ts >= ?", arrayOf(cutoffTs.toString()), null, null, "ts ASC, id ASC"
        )
        c.use { while (it.moveToNext()) out.add(rowFromCursor(it)) }
        return out
    }

    @Synchronized
    fun lastLog(): LogRow? {
        val c = readableDatabase.query("logs", null, null, null, null, null, "ts DESC, id DESC", "1")
        c.use { return if (it.moveToFirst()) rowFromCursor(it) else null }
    }

    @Synchronized
    fun logCount(): Int {
        val c = readableDatabase.rawQuery("SELECT COUNT(*) FROM logs", null)
        c.use { return if (it.moveToFirst()) it.getInt(0) else 0 }
    }

    @Synchronized
    fun pruneLogsOlderThan(cutoffTs: Long) {
        writableDatabase.delete("logs", "ts < ?", arrayOf(cutoffTs.toString()))
    }

    @Synchronized
    fun trimLogs(maxRows: Int) {
        writableDatabase.execSQL(
            "DELETE FROM logs WHERE id NOT IN (SELECT id FROM logs ORDER BY ts DESC, id DESC LIMIT $maxRows)"
        )
    }

    @Synchronized
    fun clearLogs() {
        writableDatabase.delete("logs", null, null)
    }

    private fun rowFromCursor(c: Cursor): LogRow = LogRow(
        id = c.getLong(c.getColumnIndexOrThrow("id")),
        ts = c.getLong(c.getColumnIndexOrThrow("ts")),
        level = c.getInt(c.getColumnIndexOrThrow("level")),
        status = c.getInt(c.getColumnIndexOrThrow("status")),
        plugged = c.getInt(c.getColumnIndexOrThrow("plugged")),
        tempC = c.getDouble(c.getColumnIndexOrThrow("temp")),
        voltageMv = c.getInt(c.getColumnIndexOrThrow("voltage")),
        currentMa = if (c.isNull(c.getColumnIndexOrThrow("current"))) null else c.getInt(c.getColumnIndexOrThrow("current")),
        health = c.getInt(c.getColumnIndexOrThrow("health")),
    )

    // ---------------------------------------------------------------- alarms

    @Synchronized
    fun alarms(): List<AlarmRecord> {
        val out = ArrayList<AlarmRecord>()
        val c = readableDatabase.query("alarms", null, null, null, null, null, "created_at ASC, id ASC")
        c.use { while (it.moveToNext()) out.add(alarmFromCursor(it)) }
        return out
    }

    @Synchronized
    fun saveAlarm(json: JSONObject): Long {
        val id = json.optLong("id", 0L)
        val values = ContentValues().apply {
            put("enabled", if (json.optBoolean("enabled", true)) 1 else 0)
            put("type", json.optString("type", "fully_charged"))
            put("threshold", json.optDouble("threshold", 0.0))
            put("sound", json.optString("sound", "alarm"))
            put("vibrate", if (json.optBoolean("vibrate", true)) 1 else 0)
            put("style", json.optString("style", "notify"))
            if (id == 0L) put("created_at", json.optLong("createdAt", System.currentTimeMillis()))
        }
        return if (id > 0L) {
            writableDatabase.update("alarms", values, "id = ?", arrayOf(id.toString()))
            id
        } else {
            writableDatabase.insert("alarms", null, values)
        }
    }

    @Synchronized
    fun deleteAlarm(id: Long) {
        writableDatabase.delete("alarms", "id = ?", arrayOf(id.toString()))
    }

    @Synchronized
    fun markAlarmTriggered(id: Long, ts: Long) {
        val values = ContentValues().apply { put("last_triggered", ts) }
        writableDatabase.update("alarms", values, "id = ?", arrayOf(id.toString()))
    }

    private fun alarmFromCursor(c: Cursor): AlarmRecord = AlarmRecord(
        id = c.getLong(c.getColumnIndexOrThrow("id")),
        enabled = c.getInt(c.getColumnIndexOrThrow("enabled")) == 1,
        type = c.getString(c.getColumnIndexOrThrow("type")),
        threshold = c.getDouble(c.getColumnIndexOrThrow("threshold")),
        sound = c.getString(c.getColumnIndexOrThrow("sound")),
        vibrate = c.getInt(c.getColumnIndexOrThrow("vibrate")) == 1,
        style = c.getString(c.getColumnIndexOrThrow("style")),
        createdAt = c.getLong(c.getColumnIndexOrThrow("created_at")),
        lastTriggered = c.getLong(c.getColumnIndexOrThrow("last_triggered")),
    )

    companion object {
        private const val DB_NAME = "batterybot.db"
        private const val DB_VERSION = 1

        @Volatile
        private var instance: AppDatabase? = null

        fun get(context: Context): AppDatabase =
            instance ?: synchronized(this) {
                instance ?: AppDatabase(context).also { instance = it }
            }
    }
}

/** Convenience helpers for MethodChannel results. */
fun logsToJsonArray(rows: List<LogRow>): JSONArray {
    val arr = JSONArray()
    for (row in rows) arr.put(row.toJson())
    return arr
}

fun alarmsToJsonArray(rows: List<AlarmRecord>): JSONArray {
    val arr = JSONArray()
    for (a in rows) arr.put(a.toJson())
    return arr
}
