package com.darshancomputing.BatteryIndicatorPro

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import java.util.Locale

/** Draws the dynamic large icon shown in the expanded ongoing notification. */
object NotificationArt {
    private val cache = HashMap<Int, Bitmap>()
    private var typeface: Typeface? = null

    private fun font(context: Context): Typeface {
        typeface?.let { return it }
        val tf = try {
            Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/Sora-800.ttf")
        } catch (_: Exception) {
            Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        typeface = tf
        return tf
    }

    fun largeIcon(context: Context, percent: Int): Bitmap {
        val p = percent.coerceIn(0, 100)
        synchronized(cache) {
            cache[p]?.let { return it }
        }
        val size = 192
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val pct = p / 100f
        val color = when {
            p >= 50 -> Color.parseColor("#C9F34A")
            p >= 20 -> Color.parseColor("#F5C24B")
            else -> Color.parseColor("#FF6B5E")
        }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        // rounded square backdrop
        paint.color = Color.parseColor("#121815")
        c.drawRoundRect(RectF(0f, 0f, size.toFloat(), size.toFloat()), 44f, 44f, paint)
        // ring
        val inset = 24f
        val stroke = 16f
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = stroke
        paint.strokeCap = Paint.Cap.ROUND
        paint.color = Color.argb(38, 255, 255, 255)
        val oval = RectF(inset, inset, size - inset, size - inset)
        c.drawArc(oval, 0f, 360f, false, paint)
        if (p > 0) {
            paint.color = color
            c.drawArc(oval, -90f, 360f * pct, false, paint)
        }
        // number
        paint.style = Paint.Style.FILL
        paint.color = Color.parseColor("#F2F6F0")
        paint.textAlign = Paint.Align.CENTER
        val text = p.toString()
        paint.textSize = if (p == 100) 62f else 78f
        paint.typeface = font(context)
        val y = size / 2f - (paint.ascent() + paint.descent()) / 2f
        c.drawText(text, size / 2f, y, paint)
        // percent mark
        paint.textSize = 30f
        paint.color = Color.argb(190, 242, 246, 240)
        val textWidth = paint.measureText("100".let { if (p == 100) it else "88" }) / 2f
        c.drawText("%", size / 2f + textWidth + 12f, y - 18f, paint)
        synchronized(cache) { cache[p] = bmp }
        return bmp
    }

    fun formatTime(ms: Long): String = String.format(Locale.US, "%d", ms)
}
