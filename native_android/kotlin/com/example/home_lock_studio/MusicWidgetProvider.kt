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
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.media.MediaMetadataRetriever
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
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
                val svc = Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_NAV
                    putExtra("dir", -1)
                }
                startMusicService(context, svc)
                emitWidgetNav(context, -1)
                updateAll(context)
            }
            ACTION_NEXT -> {
                val svc = Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_NAV
                    putExtra("dir", 1)
                }
                startMusicService(context, svc)
                emitWidgetNav(context, 1)
                updateAll(context)
            }
            ACTION_SHUFFLE -> {
                val prefs = context.getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                val next = !prefs.getBoolean("shuffle", false)
                prefs.edit().putBoolean("shuffle", next).apply()
                val svc = Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_SHUFFLE
                    putExtra("enabled", next)
                }
                startMusicService(context, svc)
                updateAll(context)
            }
            ACTION_REPEAT -> {
                val prefs = context.getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                val cur = prefs.getString("repeatMode", "off") ?: "off"
                val next = when (cur) {
                    "off" -> "one"
                    "one" -> "all"
                    else -> "off"
                }
                prefs.edit().putString("repeatMode", next).apply()
                val svc = Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_REPEAT
                    putExtra("mode", next)
                }
                startMusicService(context, svc)
                updateAll(context)
            }
            ACTION_PLAY_QUEUE_INDEX -> {
                val idx = intent.getIntExtra("index", -1)
                if (idx >= 0) {
                    val svc = Intent(context, MusicLyricsService::class.java).apply {
                        action = MusicLyricsService.ACTION_PLAY_QUEUE_INDEX
                        putExtra("index", idx)
                    }
                    startMusicService(context, svc)
                }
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
        const val ACTION_SHUFFLE = "com.example.home_lock_studio.MUSIC_WIDGET_SHUFFLE"
        const val ACTION_REPEAT = "com.example.home_lock_studio.MUSIC_WIDGET_REPEAT"
        const val ACTION_PLAY_QUEUE_INDEX = "com.example.home_lock_studio.MUSIC_WIDGET_PLAY_INDEX"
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

        private fun fmtTime(ms: Int): String {
            val sec = (ms / 1000).coerceIn(0, 35999)
            val m = sec / 60
            val s = sec % 60
            return String.format("%02d:%02d", m, s)
        }

        private fun withAlpha(color: Int, opacity: Float): Int {
            val a = (opacity.coerceIn(0f, 1f) * 255f).toInt().coerceIn(0, 255)
            return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
        }

        private fun buildGradientBackground(
            color1: Int,
            color2: Int,
            rainbow: Boolean,
            opacity: Float,
            targetW: Int = 640,
            targetH: Int = 420,
            cornerRadiusPx: Float = 46f
        ): Bitmap {
            val bmp = Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val colors = if (rainbow) {
                intArrayOf(
                    withAlpha(0xFFFF3B7F.toInt(), opacity),
                    withAlpha(0xFFFF9800.toInt(), opacity),
                    withAlpha(0xFFFFEB3B.toInt(), opacity),
                    withAlpha(0xFF00E676.toInt(), opacity),
                    withAlpha(0xFF00B0FF.toInt(), opacity),
                    withAlpha(0xFF7C4DFF.toInt(), opacity)
                )
            } else {
                intArrayOf(
                    withAlpha(color1, opacity),
                    withAlpha(color2, opacity)
                )
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, 0f, targetW.toFloat(), targetH.toFloat(),
                    colors, null, Shader.TileMode.CLAMP
                )
            }
            val rect = RectF(0f, 0f, targetW.toFloat(), targetH.toFloat())
            canvas.drawRoundRect(rect, cornerRadiusPx, cornerRadiusPx, paint)

            // Soft glass border highlight
            val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 3f
                color = withAlpha(Color.WHITE, (opacity * 0.35f).coerceAtLeast(0.18f))
            }
            val inset = RectF(1.5f, 1.5f, targetW - 1.5f, targetH - 1.5f)
            canvas.drawRoundRect(inset, cornerRadiusPx, cornerRadiusPx, borderPaint)
            return bmp
        }

        private fun loadAlbumArt(path: String, sizePx: Int = 180, cornerPx: Float = 30f): Bitmap? {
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
            val posMs = musicPrefs.getInt("positionMs", 0)
            val durMs = musicPrefs.getInt("durationMs", 0)
            val shuffle = musicPrefs.getBoolean("shuffle", false)
            val repeatMode = musicPrefs.getString("repeatMode", "off") ?: "off"

            val musicBg = widgetPrefs.getString("musicWidgetStyle", "gradient") ?: "gradient"
            val musicBgImagePath = widgetPrefs.getString("musicBgImagePath", null)
            val bgDim = widgetPrefs.getFloat("musicBgDim", 0.35f)
            val color1 = widgetPrefs.getInt("musicColor1", 0xFF7C4DFF.toInt())
            val color2 = widgetPrefs.getInt("musicColor2", 0xFFEC4899.toInt())
            val rainbow = widgetPrefs.getBoolean("musicRainbow", false)
            val bgOpacity = widgetPrefs.getFloat("musicBgOpacity", 0.90f)

            val views = RemoteViews(context.packageName, R.layout.music_widget)

            val photoBitmap = StudioWidgetProvider.loadRoundedBackground(
                path = musicBgImagePath,
                targetW = 640,
                targetH = 420,
                cornerRadiusPx = 46f,
                scrimOpacity = bgDim
            )

            if (photoBitmap != null) {
                views.setInt(R.id.music_widget_root, "setBackgroundResource", R.drawable.widget_bg_transparent)
                views.setImageViewBitmap(R.id.widget_bg_image, photoBitmap)
                views.setViewVisibility(R.id.widget_bg_image, View.VISIBLE)
            } else if (musicBg == "spectrum" || rainbow || musicBg == "gradient" || widgetPrefs.contains("musicColor1")) {
                val gradBmp = buildGradientBackground(
                    color1 = color1,
                    color2 = color2,
                    rainbow = rainbow,
                    opacity = bgOpacity
                )
                views.setInt(R.id.music_widget_root, "setBackgroundResource", R.drawable.widget_bg_transparent)
                views.setImageViewBitmap(R.id.widget_bg_image, gradBmp)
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

            // Rounded album cover art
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

            // Progress Bar
            val progressVal = if (durMs > 0) {
                ((posMs.toLong() * 1000L) / durMs.toLong()).toInt().coerceIn(0, 1000)
            } else 0
            views.setProgressBar(R.id.music_widget_progress, 1000, progressVal, false)
            views.setTextViewText(R.id.music_widget_pos, fmtTime(posMs))
            views.setTextViewText(R.id.music_widget_dur, fmtTime(durMs))

            // Shuffle & Repeat visual indicator
            views.setTextColor(
                R.id.music_widget_shuffle_btn,
                if (shuffle) Color.parseColor("#FFEB3B") else Color.parseColor("#CCFFFFFF")
            )
            views.setTextViewText(
                R.id.music_widget_repeat_btn,
                if (repeatMode == "one") "🔂" else "🔁"
            )
            views.setTextColor(
                R.id.music_widget_repeat_btn,
                if (repeatMode == "off") Color.parseColor("#CCFFFFFF") else Color.parseColor("#FFEB3B")
            )

            // Smart auto-advancing Up-Next Queue (2 tracks)
            val queue = try {
                JSONArray(musicPrefs.getString("songQueueJson", "[]") ?: "[]")
            } catch (_: Exception) {
                JSONArray()
            }
            if (queue.length() >= 2) {
                var curIdx = -1
                for (i in 0 until queue.length()) {
                    val obj = queue.optJSONObject(i) ?: continue
                    val p = obj.optString("path", "")
                    val t = obj.optString("title", "")
                    if (currentPath.isNotBlank() && p == currentPath) {
                        curIdx = i
                        break
                    }
                    if (title.isNotBlank() && t == title) {
                        curIdx = i
                        break
                    }
                }
                val next1Idx = (curIdx + 1) % queue.length()
                val next1Obj = queue.optJSONObject(next1Idx)
                views.setViewVisibility(R.id.music_widget_queue, View.VISIBLE)
                views.setViewVisibility(R.id.music_widget_next_row_1, View.VISIBLE)
                views.setTextViewText(
                    R.id.music_widget_next_title_1,
                    next1Obj?.optString("title", "الأغنية القادمة") ?: "الأغنية القادمة"
                )
                val play1Intent = Intent(context, MusicWidgetProvider::class.java).apply {
                    action = ACTION_PLAY_QUEUE_INDEX
                    putExtra("index", next1Idx)
                }
                views.setOnClickPendingIntent(
                    R.id.music_widget_next_row_1,
                    PendingIntent.getBroadcast(
                        context, 800 + appWidgetId, play1Intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                )

                if (queue.length() >= 3) {
                    val next2Idx = (curIdx + 2) % queue.length()
                    val next2Obj = queue.optJSONObject(next2Idx)
                    views.setViewVisibility(R.id.music_widget_next_row_2, View.VISIBLE)
                    views.setTextViewText(
                        R.id.music_widget_next_title_2,
                        next2Obj?.optString("title", "الأغنية اللي بعدها") ?: "الأغنية اللي بعدها"
                    )
                    val play2Intent = Intent(context, MusicWidgetProvider::class.java).apply {
                        action = ACTION_PLAY_QUEUE_INDEX
                        putExtra("index", next2Idx)
                    }
                    views.setOnClickPendingIntent(
                        R.id.music_widget_next_row_2,
                        PendingIntent.getBroadcast(
                            context, 900 + appWidgetId, play2Intent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                    )
                } else {
                    views.setViewVisibility(R.id.music_widget_next_row_2, View.GONE)
                }
            } else {
                views.setViewVisibility(R.id.music_widget_queue, View.GONE)
            }

            // Open app on root/cover/text tap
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

            // Transport PendingIntents
            views.setOnClickPendingIntent(
                R.id.music_widget_shuffle_btn,
                PendingIntent.getBroadcast(
                    context, 600 + appWidgetId,
                    Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_SHUFFLE },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            views.setOnClickPendingIntent(
                R.id.music_widget_prev_btn,
                PendingIntent.getBroadcast(
                    context, 400 + appWidgetId,
                    Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_PREV },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            views.setOnClickPendingIntent(
                R.id.music_widget_play_btn,
                PendingIntent.getBroadcast(
                    context, 200 + appWidgetId,
                    Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_TOGGLE },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            views.setOnClickPendingIntent(
                R.id.music_widget_next_btn,
                PendingIntent.getBroadcast(
                    context, 500 + appWidgetId,
                    Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_NEXT },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            views.setOnClickPendingIntent(
                R.id.music_widget_repeat_btn,
                PendingIntent.getBroadcast(
                    context, 700 + appWidgetId,
                    Intent(context, MusicWidgetProvider::class.java).apply { action = ACTION_REPEAT },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
