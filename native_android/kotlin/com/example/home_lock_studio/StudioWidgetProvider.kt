package com.example.home_lock_studio

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.BatteryManager
import android.view.View
import android.widget.RemoteViews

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
        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences("studio_widget_prefs", Context.MODE_PRIVATE)
            val title = prefs.getString("title", "ستايل هوم") ?: "ستايل هوم"
            val subtitle = prefs.getString("subtitle", "تخصيصك اليومي") ?: "تخصيصك اليومي"
            val logo = prefs.getString("logo", "✦") ?: "✦"
            val style = prefs.getString("style", "dark") ?: "dark"
            val showDate = prefs.getBoolean("showDate", true)
            val showBattery = prefs.getBoolean("showBattery", true)
            val accentHex = prefs.getString("accentHex", "#7C4DFF") ?: "#7C4DFF"

            val views = RemoteViews(context.packageName, R.layout.studio_widget)

            val bgRes = when (style) {
                "light" -> R.drawable.widget_bg_light
                "glass" -> R.drawable.widget_bg_glass
                "accent" -> R.drawable.widget_bg_accent
                else -> R.drawable.widget_bg_dark
            }
            views.setInt(R.id.widget_root, "setBackgroundResource", bgRes)

            val primaryColor = if (style == "light") Color.parseColor("#18181B") else Color.WHITE
            val secondaryColor = if (style == "light") Color.parseColor("#52525B") else Color.parseColor("#CCFFFFFF")
            val accentColor = try {
                Color.parseColor(accentHex)
            } catch (_: Exception) {
                Color.parseColor("#7C4DFF")
            }

            views.setTextViewText(R.id.widget_logo, logo)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_subtitle, subtitle)

            views.setTextColor(R.id.widget_clock, primaryColor)
            views.setTextColor(R.id.widget_date, secondaryColor)
            views.setTextColor(R.id.widget_title, primaryColor)
            views.setTextColor(R.id.widget_subtitle, secondaryColor)
            views.setTextColor(R.id.widget_logo, if (style == "accent") Color.WHITE else accentColor)

            views.setViewVisibility(R.id.widget_date, if (showDate) View.VISIBLE else View.GONE)

            if (showBattery) {
                val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val level = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                views.setTextViewText(R.id.widget_battery, if (level in 0..100) "$level%" else "--%")
                views.setTextColor(R.id.widget_battery, if (style == "accent") Color.WHITE else accentColor)
                views.setViewVisibility(R.id.widget_battery, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_battery, View.GONE)
            }

            val launchIntent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
