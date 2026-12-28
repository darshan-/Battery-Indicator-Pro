package com.darshancomputing.BatteryIndicatorPro

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject

/** Renders the two home screen widgets from the latest battery reading. */
object Widgets {
    fun updateAll(context: Context, snap: BatterySnapshot, etaText: String) {
        val mgr = AppWidgetManager.getInstance(context)
        val fullIds = mgr.getAppWidgetIds(ComponentName(context, FullWidgetProvider::class.java))
        for (id in fullIds) mgr.updateAppWidget(id, fullViews(context, snap, etaText))
        val circleIds = mgr.getAppWidgetIds(ComponentName(context, CircleWidgetProvider::class.java))
        for (id in circleIds) mgr.updateAppWidget(id, circleViews(context, snap))
    }

    /** Called by widget providers: render from the last snapshot the monitor saved. */
    fun updateAllFromSaved(context: Context) {
        val store = SettingsStore(context)
        val snap = try {
            val raw = store.getString(SettingsStore.RT_LAST_SNAPSHOT)
            if (raw.isNullOrEmpty()) BatterySnapshot.current(context) else BatterySnapshot.fromJson(JSONObject(raw))
        } catch (_: Exception) {
            BatterySnapshot.current(context)
        }
        val eta = store.getString(SettingsStore.RT_ETA) ?: ""
        updateAll(context, snap, eta)
    }

    fun fullViews(context: Context, snap: BatterySnapshot, etaText: String): RemoteViews {
        val rv = RemoteViews(context.packageName, R.layout.widget_full)
        val p = snap.percent.coerceIn(0, 100)
        val store = SettingsStore(context)
        val unit = store.getString(SettingsStore.KEY_TEMP_UNIT, "c") ?: "c"
        rv.setTextViewText(R.id.widget_level, "$p%")
        rv.setTextViewText(R.id.widget_state, snap.widgetStateLabel().uppercase())
        rv.setTextViewText(R.id.widget_eta, etaText)
        val details = buildString {
            append(Formats.temp(snap.tempC, unit))
            if (snap.voltageMv > 0) {
                append("  ·  ")
                append(Formats.voltage(snap.voltageMv))
            }
        }
        rv.setTextViewText(R.id.widget_details, details)
        val barRes = context.resources.getIdentifier("widget_bar_$p", "drawable", context.packageName)
        if (barRes != 0) rv.setImageViewResource(R.id.widget_bar, barRes)
        rv.setOnClickPendingIntent(R.id.widget_root, openApp(context, 11))
        return rv
    }

    fun circleViews(context: Context, snap: BatterySnapshot): RemoteViews {
        val rv = RemoteViews(context.packageName, R.layout.widget_circle)
        val p = snap.percent.coerceIn(0, 100)
        rv.setTextViewText(R.id.widget_circle_level, "$p%")
        rv.setTextViewText(R.id.widget_circle_state, snap.widgetStateLabel())
        val ringRes = context.resources.getIdentifier("widget_ring_$p", "drawable", context.packageName)
        if (ringRes != 0) rv.setImageViewResource(R.id.widget_circle_ring, ringRes)
        rv.setOnClickPendingIntent(R.id.widget_circle_root, openApp(context, 12))
        return rv
    }

    private fun openApp(context: Context, requestCode: Int): PendingIntent =
        PendingIntent.getActivity(
            context,
            requestCode,
            AppNotifications.openAppIntent(context),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    /** Ask the monitor to refresh widgets right away; safe to call from a provider. */
    fun nudgeService(context: Context) {
        try {
            if (SettingsStore(context).getBoolean(SettingsStore.KEY_MONITOR_ENABLED, true)) {
                MonitorService.refresh(context)
            }
        } catch (_: Exception) {
        }
    }
}

class FullWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        Widgets.updateAllFromSaved(context)
        Widgets.nudgeService(context)
    }

    override fun onEnabled(context: Context) {
        Widgets.nudgeService(context)
    }
}

class CircleWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        Widgets.updateAllFromSaved(context)
        Widgets.nudgeService(context)
    }

    override fun onEnabled(context: Context) {
        Widgets.nudgeService(context)
    }
}
