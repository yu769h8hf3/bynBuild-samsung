package com.example.home_lock_studio

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.os.BatteryManager
import android.view.View
import android.widget.RemoteViews
import java.io.File

class StudioWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        fun updateAll(context: Context): Int {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, StudioWidgetProvider::class.java)
            )
            for (id in ids) {
                updateAppWidget(context, manager, id)
            }
            return ids.size
        }

        fun loadRoundedBackground(
            path: String?,
            targetW: Int,
            targetH: Int,
            cornerRadiusPx: Float,
            scrimOpacity: Float
        ): Bitmap? {
            if (path.isNullOrBlank()) return null
            val file = File(path)
            if (!file.exists()) return null
            return try {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(file.absolutePath, bounds)
                var sample = 1
                while ((bounds.outWidth / sample) > targetW * 2 || (bounds.outHeight / sample) > targetH * 2) {
                    sample *= 2
                }
                val opts = BitmapFactory.Options().apply { inSampleSize = sample }
                val src = BitmapFactory.decodeFile(file.absolutePath, opts) ?: return null

                // Center-crop to target aspect ratio
                val scale = maxOf(
                    targetW.toFloat() / src.width,
                    targetH.toFloat() / src.height
                )
                val cropW = (targetW / scale).toInt().coerceIn(1, src.width)
                val cropH = (targetH / scale).toInt().coerceIn(1, src.height)
                val left = ((src.width - cropW) / 2).coerceAtLeast(0)
                val top = ((src.height - cropH) / 2).coerceAtLeast(0)

                val out = Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(out)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                val rectF = RectF(0f, 0f, targetW.toFloat(), targetH.toFloat())
                canvas.drawRoundRect(rectF, cornerRadiusPx, cornerRadiusPx, paint)

                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
                canvas.drawBitmap(
                    src,
                    Rect(left, top, left + cropW, top + cropH),
                    Rect(0, 0, targetW, targetH),
                    paint
                )

                val alpha = (scrimOpacity.coerceIn(0f, 0.85f) * 255).toInt()
                if (alpha > 0) {
                    val scrimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.argb(alpha, 0, 0, 0)
                    }
                    canvas.drawRoundRect(rectF, cornerRadiusPx, cornerRadiusPx, scrimPaint)
                }

                if (src != out) src.recycle()
                out
            } catch (_: Exception) {
                null
            }
        }

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences("studio_widget_prefs", Context.MODE_PRIVATE)
            val title = prefs.getString("title", "ستايل هوم") ?: "ستايل هوم"
            val subtitle = prefs.getString("subtitle", "تخصيصك اليومي") ?: "تخصيصك اليومي"
            val logo = prefs.getString("logo", "✦") ?: "✦"
            val style = prefs.getString("style", "transparent") ?: "transparent"
            val clockLayout = prefs.getString("clockLayout", "samsungTransparent") ?: "samsungTransparent"
            val showDate = prefs.getBoolean("showDate", true)
            val showBattery = prefs.getBoolean("showBattery", true)
            val accentHex = prefs.getString("accentHex", "#7C4DFF") ?: "#7C4DFF"
            val bgImagePath = prefs.getString("bgImagePath", null)
            val bgDim = prefs.getFloat("bgDim", 0.30f)

            val layoutRes = when (clockLayout) {
                "samsungTransparent" -> R.layout.studio_widget_samsung
                "stacked" -> R.layout.studio_widget_stacked
                "minimal" -> R.layout.studio_widget_minimal
                "block" -> R.layout.studio_widget_block
                "dateFirst" -> R.layout.studio_widget_date_first
                else -> R.layout.studio_widget
            }

            val views = RemoteViews(context.packageName, layoutRes)

            val bgBitmap = loadRoundedBackground(
                path = bgImagePath,
                targetW = 560,
                targetH = 280,
                cornerRadiusPx = 42f,
                scrimOpacity = bgDim
            )

            if (bgBitmap != null) {
                views.setInt(R.id.widget_root, "setBackgroundResource", R.drawable.widget_bg_transparent)
                views.setImageViewBitmap(R.id.widget_bg_image, bgBitmap)
                views.setViewVisibility(R.id.widget_bg_image, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_bg_image, View.GONE)
                val bgRes = when (style) {
                    "transparent" -> R.drawable.widget_bg_transparent
                    "clear_glass" -> R.drawable.widget_bg_clear_glass
                    "light" -> R.drawable.widget_bg_light
                    "glass" -> R.drawable.widget_bg_glass
                    "block" -> R.drawable.widget_bg_block
                    "neon" -> R.drawable.widget_bg_neon
                    "accent", "gradient_purple" -> R.drawable.widget_bg_gradient_purple
                    "gradient_ocean" -> R.drawable.widget_bg_gradient_ocean
                    "gradient_sunset" -> R.drawable.widget_bg_gradient_sunset
                    "gradient_emerald" -> R.drawable.widget_bg_gradient_emerald
                    else -> R.drawable.widget_bg_dark
                }
                views.setInt(R.id.widget_root, "setBackgroundResource", bgRes)
            }

            val hasPhoto = bgBitmap != null
            val isLight = !hasPhoto && style == "light"
            val isGradient = !hasPhoto && (style.startsWith("gradient_") || style == "accent")
            val accentColor = try {
                Color.parseColor(accentHex)
            } catch (_: Exception) {
                Color.parseColor("#7C4DFF")
            }

            val primaryColor = when {
                isLight -> Color.parseColor("#18181B")
                !hasPhoto && style == "neon" -> accentColor
                clockLayout == "samsungTransparent" -> Color.parseColor("#E6FFFFFF")
                else -> Color.WHITE
            }
            val secondaryColor = when {
                isLight -> Color.parseColor("#52525B")
                else -> Color.parseColor("#E0FFFFFF")
            }
            val badgeColor = when {
                isGradient || hasPhoto -> Color.WHITE
                else -> accentColor
            }

            when (clockLayout) {
                "samsungTransparent" -> {
                    views.setTextColor(R.id.widget_clock, primaryColor)
                    views.setTextColor(R.id.widget_date, secondaryColor)
                    views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)
                    views.setTextViewText(R.id.widget_title, title)
                    views.setTextColor(R.id.widget_title, secondaryColor)
                    views.setViewVisibility(R.id.widget_title, if (title.isNotBlank()) View.VISIBLE else View.GONE)
                    if (showBattery) {
                        val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                        val level = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                        val bat = if (level in 0..100) " • $level%" else ""
                        views.setTextViewText(R.id.widget_battery, bat)
                        views.setTextColor(R.id.widget_battery, badgeColor)
                        views.setViewVisibility(R.id.widget_battery, View.VISIBLE)
                    } else {
                        views.setViewVisibility(R.id.widget_battery, View.GONE)
                    }
                }
                "stacked" -> {
                    views.setTextViewText(R.id.widget_logo, logo)
                    views.setTextColor(R.id.widget_logo, badgeColor)
                    views.setViewVisibility(R.id.widget_logo, if (logo.isNotEmpty()) View.VISIBLE else View.GONE)
                    views.setTextColor(R.id.widget_hour, primaryColor)
                    views.setTextColor(R.id.widget_minute, secondaryColor)
                    views.setTextColor(R.id.widget_date, secondaryColor)
                    views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)
                    applyBattery(context, views, showBattery, badgeColor)
                }
                "minimal" -> {
                    views.setTextColor(R.id.widget_clock, primaryColor)
                    views.setTextColor(R.id.widget_date, secondaryColor)
                    views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)
                    views.setTextViewText(R.id.widget_subtitle, subtitle)
                    views.setTextColor(R.id.widget_subtitle, secondaryColor)
                    views.setViewVisibility(R.id.widget_subtitle, if (subtitle.isNotBlank()) View.VISIBLE else View.GONE)
                }
                "block" -> {
                    views.setTextViewText(R.id.widget_logo, logo)
                    views.setTextColor(R.id.widget_logo, badgeColor)
                    views.setTextViewText(R.id.widget_title, title)
                    views.setTextColor(R.id.widget_title, primaryColor)
                    views.setTextViewText(R.id.widget_subtitle, subtitle)
                    views.setTextColor(R.id.widget_subtitle, secondaryColor)
                    views.setTextColor(R.id.widget_clock, primaryColor)
                    views.setTextColor(R.id.widget_date, secondaryColor)
                    views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)
                    applyBattery(context, views, showBattery, badgeColor)
                }
                "dateFirst" -> {
                    views.setTextViewText(R.id.widget_logo, logo)
                    views.setTextColor(R.id.widget_logo, badgeColor)
                    views.setTextViewText(R.id.widget_title, title)
                    views.setTextColor(R.id.widget_title, secondaryColor)
                    views.setTextColor(R.id.widget_clock, primaryColor)
                    views.setTextColor(R.id.widget_date, secondaryColor)
                    views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)
                    applyBattery(context, views, showBattery, badgeColor)
                }
                else -> {
                    views.setTextViewText(R.id.widget_logo, logo)
                    views.setTextViewText(R.id.widget_title, title)
                    views.setTextViewText(R.id.widget_subtitle, subtitle)
                    views.setTextColor(R.id.widget_clock, primaryColor)
                    views.setTextColor(R.id.widget_date, secondaryColor)
                    views.setTextColor(R.id.widget_title, primaryColor)
                    views.setTextColor(R.id.widget_subtitle, secondaryColor)
                    views.setTextColor(R.id.widget_logo, badgeColor)
                    views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)
                    applyBattery(context, views, showBattery, badgeColor)
                }
            }

            val launchIntent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun applyBattery(
            context: Context,
            views: RemoteViews,
            showBattery: Boolean,
            color: Int
        ) {
            if (showBattery) {
                val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val level = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                views.setTextViewText(R.id.widget_battery, if (level in 0..100) "$level%" else "--%")
                views.setTextColor(R.id.widget_battery, color)
                views.setViewVisibility(R.id.widget_battery, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_battery, View.GONE)
            }
        }
    }
}
