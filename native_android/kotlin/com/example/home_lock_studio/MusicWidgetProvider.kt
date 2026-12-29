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
import android.media.MediaMetadataRetriever
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import java.io.File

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
            ACTION_PREV -> {
                emitWidgetNav(context, -1)
                updateAll(context)
            }
            ACTION_NEXT -> {
                emitWidgetNav(context, 1)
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
        const val ACTION_PREV = "com.example.home_lock_studio.MUSIC_WIDGET_PREV"
        const val ACTION_NEXT = "com.example.home_lock_studio.MUSIC_WIDGET_NEXT"
        const val ACTION_STOP = "com.example.home_lock_studio.MUSIC_WIDGET_STOP"
        const val ACTION_REFRESH = "com.example.home_lock_studio.MUSIC_WIDGET_REFRESH"

        private fun emitWidgetNav(context: Context, dir: Int) {
            val prefs = context.getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
            val seq = prefs.getInt("widgetNavSeq", 0) + 1
            prefs.edit()
                .putInt("widgetNavSeq", seq)
                .putInt("widgetNavDir", dir)
                .apply()
        }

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

        private fun loadAlbumArt(path: String, sizePx: Int = 160, cornerPx: Float = 26f): Bitmap? {
            if (path.isBlank() || !File(path).exists()) return null
            val mmr = MediaMetadataRetriever()
            return try {
                mmr.setDataSource(path)
                val artBytes = mmr.embeddedPicture ?: return null
                val raw = BitmapFactory.decodeByteArray(artBytes, 0, artBytes.size) ?: return null
                val scaled = Bitmap.createScaledBitmap(raw, sizePx, sizePx, true)
                val out = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(out)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                val rect = Rect(0, 0, sizePx, sizePx)
                val rectF = RectF(rect)
                canvas.drawARGB(0, 0, 0, 0)
                paint.color = Color.WHITE
                canvas.drawRoundRect(rectF, cornerPx, cornerPx, paint)
                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
                canvas.drawBitmap(scaled, rect, rect, paint)
                if (scaled != raw) scaled.recycle()
                raw.recycle()
                out
            } catch (_: Exception) {
                null
            } finally {
                try {
                    mmr.release()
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
            val currentPath = musicPrefs.getString("currentPath", "") ?: ""
            val musicBg = widgetPrefs.getString("musicWidgetStyle", "transparent") ?: "transparent"
            val musicBgImagePath = widgetPrefs.getString("musicBgImagePath", null)
            val bgDim = widgetPrefs.getFloat("musicBgDim", 0.35f)

            val views = RemoteViews(context.packageName, R.layout.music_widget)

            val bgBitmap = StudioWidgetProvider.loadRoundedBackground(
                path = musicBgImagePath,
                targetW = 560,
                targetH = 200,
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

            // Embedded album cover art (Samsung Music style)
            val coverBmp = loadAlbumArt(currentPath)
            if (coverBmp != null) {
                views.setImageViewBitmap(R.id.music_widget_cover, coverBmp)
                views.setViewVisibility(R.id.music_widget_cover, View.VISIBLE)
                views.setViewVisibility(R.id.music_widget_icon, View.GONE)
            } else {
                views.setViewVisibility(R.id.music_widget_cover, View.GONE)
                views.setViewVisibility(R.id.music_widget_icon, View.VISIBLE)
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
            views.setOnClickPendingIntent(R.id.music_widget_cover, openPending)

            val prevIntent = Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_PREV }
            views.setOnClickPendingIntent(
                R.id.music_widget_prev_btn,
                PendingIntent.getBroadcast(
                    context, 400 + appWidgetId, prevIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            val toggleIntent = Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_TOGGLE }
            views.setOnClickPendingIntent(
                R.id.music_widget_play_btn,
                PendingIntent.getBroadcast(
                    context, 200 + appWidgetId, toggleIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            val nextIntent = Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_NEXT }
            views.setOnClickPendingIntent(
                R.id.music_widget_next_btn,
                PendingIntent.getBroadcast(
                    context, 500 + appWidgetId, nextIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            val stopIntent = Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_STOP }
            views.setOnClickPendingIntent(
                R.id.music_widget_stop_btn,
                PendingIntent.getBroadcast(
                    context, 300 + appWidgetId, stopIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
