package com.example.home_lock_studio

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.view.View
import android.widget.RemoteViews

class MusicWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_TOGGLE -> {
                val svc = Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_TOGGLE
                }
                startMusicService(context, svc)
                updateAll(context)
            }
            ACTION_STOP -> {
                val svc = Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_STOP
                }
                try {
                    context.startService(svc)
                } catch (_: Exception) {
                }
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

    companion object {
        const val ACTION_TOGGLE = "com.example.home_lock_studio.MUSIC_WIDGET_TOGGLE"
        const val ACTION_STOP = "com.example.home_lock_studio.MUSIC_WIDGET_STOP"
        const val ACTION_REFRESH = "com.example.home_lock_studio.MUSIC_WIDGET_REFRESH"

        fun updateAll(context: Context): Int {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MusicWidgetProvider::class.java)
            )
            for (id in ids) {
                updateAppWidget(context, manager, id)
            }
            return ids.size
        }

        private fun startMusicService(context: Context, intent: Intent) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (_: Exception) {
                try {
                    context.startService(intent)
                } catch (_: Exception) {
                }
            }
        }

        fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val musicPrefs = context.getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
            val widgetPrefs = context.getSharedPreferences("studio_widget_prefs", Context.MODE_PRIVATE)

            val isPlaying = musicPrefs.getBoolean("isPlaying", false)
            val title = musicPrefs.getString("currentTitle", "") ?: ""
            val lyric = musicPrefs.getString("currentLyric", "") ?: ""
            val musicBg = widgetPrefs.getString("musicWidgetStyle", "transparent") ?: "transparent"
            val musicBgImagePath = widgetPrefs.getString("musicBgImagePath", null)
            val bgDim = widgetPrefs.getFloat("musicBgDim", 0.35f)

            val views = RemoteViews(context.packageName, R.layout.music_widget)

            val bgBitmap = StudioWidgetProvider.loadRoundedBackground(
                path = musicBgImagePath,
                targetW = 560,
                targetH = 180,
                cornerRadiusPx = 38f,
                scrimOpacity = bgDim
            )

            if (bgBitmap != null) {
                views.setInt(R.id.music_widget_root, "setBackgroundResource", R.drawable.widget_bg_transparent)
                views.setImageViewBitmap(R.id.widget_bg_image, bgBitmap)
                views.setViewVisibility(R.id.widget_bg_image, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_bg_image, View.GONE)
                val bgRes = when (musicBg) {
                    "clear_glass" -> R.drawable.widget_bg_clear_glass
                    "glass" -> R.drawable.widget_bg_glass
                    "dark" -> R.drawable.widget_bg_dark
                    "block" -> R.drawable.widget_bg_block
                    else -> R.drawable.widget_bg_transparent
                }
                views.setInt(R.id.music_widget_root, "setBackgroundResource", bgRes)
            }

            val displayTitle = if (title.isNotBlank()) title else "ستايل هوم • الأغاني"
            val displayLyric = when {
                lyric.isNotBlank() -> lyric
                isPlaying -> "♪ جاري التشغيل..."
                else -> "اضغط لفتح المشغّل واختيار أغنية"
            }

            views.setTextViewText(R.id.music_widget_title, displayTitle)
            views.setTextViewText(R.id.music_widget_lyric, displayLyric)
            views.setTextViewText(R.id.music_widget_play_btn, if (isPlaying) "❚❚" else "▶")
            views.setTextColor(R.id.music_widget_title, Color.WHITE)
            views.setTextColor(R.id.music_widget_lyric, Color.parseColor("#E6FFFFFF"))

            val openIntent = Intent(context, MainActivity::class.java)
            val openPending = PendingIntent.getActivity(
                context,
                100 + appWidgetId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.music_widget_root, openPending)
            views.setOnClickPendingIntent(R.id.music_widget_text_area, openPending)
            views.setOnClickPendingIntent(R.id.music_widget_icon, openPending)

            val toggleIntent = Intent(context, MusicWidgetProvider::class.java).apply {
                action = ACTION_TOGGLE
            }
            val togglePending = PendingIntent.getBroadcast(
                context,
                200 + appWidgetId,
                toggleIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.music_widget_play_btn, togglePending)

            val stopIntent = Intent(context, MusicWidgetProvider::class.java).apply {
                action = ACTION_STOP
            }
            val stopPending = PendingIntent.getBroadcast(
                context,
                300 + appWidgetId,
                stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.music_widget_stop_btn, stopPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
