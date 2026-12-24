package com.example.home_lock_studio

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.SurfaceHolder
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

class StudioLiveWallpaperService : WallpaperService() {
    override fun onCreateEngine(): Engine = StudioEngine()

    inner class StudioEngine : Engine() {
        private val handler = Handler(Looper.getMainLooper())
        private var visible = false
        private var cachedPath: String? = null
        private var cachedBitmap: Bitmap? = null

        private val drawRunnable = object : Runnable {
            override fun run() {
                drawFrame()
                if (visible) {
                    val prefs = getSharedPreferences("studio_lock_prefs", Context.MODE_PRIVATE)
                    val showSeconds = prefs.getBoolean("showSeconds", false)
                    val delay = if (showSeconds) 1000L else 15000L
                    handler.postDelayed(this, delay)
                }
            }
        }

        override fun onVisibilityChanged(visible: Boolean) {
            this.visible = visible
            handler.removeCallbacks(drawRunnable)
            if (visible) {
                handler.post(drawRunnable)
            }
        }

        override fun onSurfaceDestroyed(holder: SurfaceHolder) {
            super.onSurfaceDestroyed(holder)
            visible = false
            handler.removeCallbacks(drawRunnable)
        }

        override fun onDestroy() {
            super.onDestroy()
            visible = false
            handler.removeCallbacks(drawRunnable)
            cachedBitmap?.recycle()
            cachedBitmap = null
        }

        private fun getBackgroundBitmap(path: String?, w: Int, h: Int): Bitmap? {
            if (path.isNullOrBlank()) return null
            val file = File(path)
            if (!file.exists()) return null
            if (path == cachedPath && cachedBitmap != null && !cachedBitmap!!.isRecycled) {
                return cachedBitmap
            }
            return try {
                val decoded = BitmapFactory.decodeFile(path) ?: return null
                val scale = maxOf(w.toFloat() / decoded.width, h.toFloat() / decoded.height)
                val sw = (decoded.width * scale).toInt().coerceAtLeast(1)
                val sh = (decoded.height * scale).toInt().coerceAtLeast(1)
                val scaled = Bitmap.createScaledBitmap(decoded, sw, sh, true)
                val x = ((sw - w) / 2).coerceAtLeast(0)
                val y = ((sh - h) / 2).coerceAtLeast(0)
                val cropped = Bitmap.createBitmap(
                    scaled,
                    x,
                    y,
                    min(w, scaled.width - x),
                    min(h, scaled.height - y)
                )
                if (scaled != cropped) scaled.recycle()
                if (decoded != cropped) decoded.recycle()
                cachedBitmap?.recycle()
                cachedBitmap = cropped
                cachedPath = path
                cropped
            } catch (_: Exception) {
                null
            }
        }

        private fun drawFrame() {
            val holder = surfaceHolder
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas()
                if (canvas == null) return
                val w = canvas.width
                val h = canvas.height
                val prefs = getSharedPreferences("studio_lock_prefs", Context.MODE_PRIVATE)

                val bgPath = prefs.getString("bgPath", null)
                val clockStyle = prefs.getString("clockStyle", "stacked") ?: "stacked"
                val clockSizeDp = prefs.getFloat("clockSize", 56f)
                val clockColor = prefs.getInt("clockColor", Color.WHITE)
                val showDate = prefs.getBoolean("showDate", true)
                val showSeconds = prefs.getBoolean("showSeconds", false)
                val showLogo = prefs.getBoolean("showLogo", true)
                val logoIcon = prefs.getString("logoIcon", "✦") ?: "✦"
                val logoText = prefs.getString("logoText", "ستايل هوم") ?: "ستايل هوم"

                val bg = getBackgroundBitmap(bgPath, w, h)
                if (bg != null) {
                    canvas.drawBitmap(bg, null, Rect(0, 0, w, h), null)
                } else {
                    val bgPaint = Paint().apply {
                        shader = LinearGradient(
                            0f, 0f, 0f, h.toFloat(),
                            Color.parseColor("#0F1028"),
                            Color.parseColor("#2B1B4E"),
                            Shader.TileMode.CLAMP
                        )
                    }
                    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bgPaint)
                }

                // طبقة تباين خفيفة لوضوح الساعة
                canvas.drawColor(Color.argb(65, 0, 0, 0))

                val now = Date()
                val scaleFactor = w / 400f
                val centerX = w / 2f
                val topY = h * 0.21f

                if (showLogo) {
                    val label = if (logoText.isNotBlank()) "$logoIcon  $logoText" else logoIcon
                    val logoPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.WHITE
                        textSize = 16f * scaleFactor
                        textAlign = Paint.Align.CENTER
                        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                        setShadowLayer(8f, 0f, 2f, Color.argb(180, 0, 0, 0))
                    }
                    canvas.drawText(label, centerX, topY, logoPaint)
                }

                val clockTextSize = clockSizeDp * scaleFactor * 1.15f
                val clockPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = clockColor
                    textAlign = Paint.Align.CENTER
                    textSize = clockTextSize
                    typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    setShadowLayer(if (clockStyle == "neon") 28f else 14f, 0f, 4f, if (clockStyle == "neon") clockColor else Color.argb(170, 0, 0, 0))
                }

                var afterClockY = topY + clockTextSize * 1.1f
                when (clockStyle) {
                    "stacked" -> {
                        val hh = SimpleDateFormat("HH", Locale.ENGLISH).format(now)
                        val mm = SimpleDateFormat("mm", Locale.ENGLISH).format(now)
                        val y1 = topY + clockTextSize * 0.98f
                        val y2 = y1 + clockTextSize * 0.88f
                        canvas.drawText(hh, centerX, y1, clockPaint)
                        canvas.drawText(mm, centerX, y2, clockPaint)
                        afterClockY = y2 + 22f * scaleFactor
                    }
                    "analog" -> {
                        val radius = min(w, h) * 0.16f
                        val cy = topY + radius + 24f * scaleFactor
                        drawAnalog(canvas, centerX, cy, radius, clockColor, now)
                        afterClockY = cy + radius + 30f * scaleFactor
                    }
                    "minimal" -> {
                        val pattern = if (showSeconds) "HH:mm:ss" else "HH:mm"
                        val timeText = SimpleDateFormat(pattern, Locale.ENGLISH).format(now)
                        clockPaint.typeface = Typeface.create("sans-serif-thin", Typeface.NORMAL)
                        clockPaint.textSize = clockTextSize * 0.88f
                        val y = topY + clockTextSize * 1.05f
                        canvas.drawText(timeText, centerX, y, clockPaint)
                        afterClockY = y + 26f * scaleFactor
                    }
                    else -> {
                        val pattern = if (showSeconds) "HH:mm:ss" else "HH:mm"
                        val timeText = SimpleDateFormat(pattern, Locale.ENGLISH).format(now)
                        clockPaint.textSize = clockTextSize * 0.88f
                        val y = topY + clockTextSize * 1.05f
                        canvas.drawText(timeText, centerX, y, clockPaint)
                        afterClockY = y + 26f * scaleFactor
                    }
                }

                if (showDate) {
                    val dateStr = SimpleDateFormat("EEEE، d MMMM", Locale("ar")).format(now)
                    val datePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = clockColor
                        alpha = 225
                        textSize = 18f * scaleFactor
                        textAlign = Paint.Align.CENTER
                        setShadowLayer(8f, 0f, 2f, Color.argb(170, 0, 0, 0))
                    }
                    canvas.drawText(dateStr, centerX, afterClockY, datePaint)
                }
            } finally {
                if (canvas != null) {
                    try {
                        holder.unlockCanvasAndPost(canvas)
                    } catch (_: Exception) {
                    }
                }
            }
        }

        private fun drawAnalog(
            canvas: Canvas,
            cx: Float,
            cy: Float,
            radius: Float,
            color: Int,
            now: Date
        ) {
            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = Color.argb(80, 0, 0, 0)
            }
            val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                style = Paint.Style.STROKE
                strokeWidth = 5f
            }
            canvas.drawCircle(cx, cy, radius, fill)
            canvas.drawCircle(cx, cy, radius, ring)

            for (i in 0 until 12) {
                val a = Math.toRadians((i * 30 - 90).toDouble())
                val x1 = (cx + cos(a) * radius * 0.80f).toFloat()
                val y1 = (cy + sin(a) * radius * 0.80f).toFloat()
                val x2 = (cx + cos(a) * radius * 0.93f).toFloat()
                val y2 = (cy + sin(a) * radius * 0.93f).toFloat()
                canvas.drawLine(x1, y1, x2, y2, ring)
            }

            val cal = java.util.Calendar.getInstance().apply { time = now }
            val hAngle = Math.toRadians(((cal.get(java.util.Calendar.HOUR) + cal.get(java.util.Calendar.MINUTE) / 60f) * 30 - 90).toDouble())
            val mAngle = Math.toRadians((cal.get(java.util.Calendar.MINUTE) * 6 - 90).toDouble())

            val hand = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                strokeCap = Paint.Cap.ROUND
                strokeWidth = 8f
            }
            canvas.drawLine(
                cx, cy,
                (cx + cos(hAngle) * radius * 0.50f).toFloat(),
                (cy + sin(hAngle) * radius * 0.50f).toFloat(),
                hand
            )
            hand.strokeWidth = 5f
            canvas.drawLine(
                cx, cy,
                (cx + cos(mAngle) * radius * 0.72f).toFloat(),
                (cy + sin(mAngle) * radius * 0.72f).toFloat(),
                hand
            )
            canvas.drawCircle(cx, cy, 8f, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color })
        }
    }
}
