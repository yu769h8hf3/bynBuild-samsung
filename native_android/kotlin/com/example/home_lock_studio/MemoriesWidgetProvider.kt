package com.example.home_lock_studio

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.io.File

class MemoriesWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_NEXT -> {
                shiftIndex(context, 1)
                updateAll(context)
            }
            ACTION_PREV -> {
                shiftIndex(context, -1)
                updateAll(context)
            }
            ACTION_REFRESH -> {
                updateAll(context)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelAutoRotate(context)
    }

    companion object {
        const val ACTION_NEXT = "com.example.home_lock_studio.MEMORIES_NEXT"
        const val ACTION_PREV = "com.example.home_lock_studio.MEMORIES_PREV"
        const val ACTION_REFRESH = "com.example.home_lock_studio.MEMORIES_REFRESH"
        const val PREFS_NAME = "studio_memories_prefs"

        fun getValidPaths(context: Context): List<String> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString("paths", "") ?: ""
            if (raw.isBlank()) return emptyList()
            return raw.lines().map { it.trim() }.filter { it.isNotEmpty() && File(it).exists() }
        }

        private fun shiftIndex(context: Context, delta: Int) {
            val paths = getValidPaths(context)
            if (paths.isEmpty()) return
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val cur = prefs.getInt("currentIndex", 0)
            val next = ((cur + delta) % paths.size + paths.size) % paths.size
            prefs.edit().putInt("currentIndex", next).apply()
        }

        fun scheduleAutoRotate(context: Context, intervalMinutes: Int) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, MemoriesWidgetProvider::class.java).apply {
                action = ACTION_NEXT
            }
            val pending = PendingIntent.getBroadcast(
                context,
                5501,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarm.cancel(pending)
            if (intervalMinutes > 0) {
                val ms = intervalMinutes.toLong() * 60_000L
                alarm.setInexactRepeating(
                    AlarmManager.ELAPSED_REALTIME,
                    SystemClock.elapsedRealtime() + ms,
                    ms,
                    pending
                )
            }
        }

        fun cancelAutoRotate(context: Context) {
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, MemoriesWidgetProvider::class.java).apply {
                action = ACTION_NEXT
            }
            val pending = PendingIntent.getBroadcast(
                context,
                5501,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarm.cancel(pending)
        }

        fun updateAll(context: Context): Int {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MemoriesWidgetProvider::class.java)
            )
            for (id in ids) {
                updateAppWidget(context, manager, id)
            }
            return ids.size
        }

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString("title", "ذكرياتي") ?: "ذكرياتي"
            val style = prefs.getString("style", "transparent") ?: "transparent"
            val paths = getValidPaths(context)
            val cur = if (paths.isEmpty()) 0 else (prefs.getInt("currentIndex", 0) % paths.size + paths.size) % paths.size

            val views = RemoteViews(context.packageName, R.layout.memories_widget)

            val bgRes = when (style) {
                "clear_glass" -> R.drawable.widget_bg_clear_glass
                "glass" -> R.drawable.widget_bg_glass
                "dark" -> R.drawable.widget_bg_dark
                else -> R.drawable.widget_bg_transparent
            }
            views.setInt(R.id.memories_widget_root, "setBackgroundResource", bgRes)

            if (paths.isNotEmpty()) {
                val path = paths[cur]
                val bmp = StudioWidgetProvider.loadRoundedBackground(
                    path = path,
                    targetW = 520,
                    targetH = 440,
                    cornerRadiusPx = 42f,
                    scrimOpacity = 0.14f
                )
                if (bmp != null) {
                    views.setImageViewBitmap(R.id.memories_image, bmp)
                    views.setViewVisibility(R.id.memories_image, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.memories_image, View.GONE)
                }
                views.setTextViewText(R.id.memories_badge, "✨ $title • ${cur + 1}/${paths.size}")
                views.setTextViewText(R.id.memories_caption, "اضغط ‹ › للتقليب")
            } else {
                views.setViewVisibility(R.id.memories_image, View.GONE)
                views.setTextViewText(R.id.memories_badge, "✨ $title")
                views.setTextViewText(R.id.memories_caption, "أضف صور الذكريات من التطبيق")
            }

            val nextIntent = Intent(context, MemoriesWidgetProvider::class.java).apply {
                action = ACTION_NEXT
            }
            val nextPending = PendingIntent.getBroadcast(
                context,
                600 + appWidgetId,
                nextIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.memories_next, nextPending)
            views.setOnClickPendingIntent(R.id.memories_image, nextPending)

            val prevIntent = Intent(context, MemoriesWidgetProvider::class.java).apply {
                action = ACTION_PREV
            }
            val prevPending = PendingIntent.getBroadcast(
                context,
                700 + appWidgetId,
                prevIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.memories_prev, prevPending)

            val openIntent = Intent(context, MainActivity::class.java)
            val openPending = PendingIntent.getActivity(
                context,
                800 + appWidgetId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.memories_badge, openPending)
            views.setOnClickPendingIntent(R.id.memories_caption, openPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
