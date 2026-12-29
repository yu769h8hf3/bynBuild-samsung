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
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RadialGradient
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
                startMusicService(context, Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_TOGGLE
                })
                updateAll(context)
            }
            ACTION_PREV -> {
                startMusicService(context, Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_NAV
                    putExtra("dir", -1)
                })
                emitWidgetNav(context, -1)
                updateAll(context)
            }
            ACTION_NEXT -> {
                startMusicService(context, Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_NAV
                    putExtra("dir", 1)
                })
                emitWidgetNav(context, 1)
                updateAll(context)
            }
            ACTION_SHUFFLE -> {
                val prefs = context.getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                val next = !prefs.getBoolean("shuffle", false)
                prefs.edit().putBoolean("shuffle", next).apply()
                startMusicService(context, Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_SHUFFLE
                    putExtra("enabled", next)
                })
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
                startMusicService(context, Intent(context, MusicLyricsService::class.java).apply {
                    action = MusicLyricsService.ACTION_REPEAT
                    putExtra("mode", next)
                })
                updateAll(context)
            }
            ACTION_PLAY_QUEUE_INDEX -> {
                val idx = intent.getIntExtra("index", -1)
                if (idx >= 0) {
                    startMusicService(context, Intent(context, MusicLyricsService::class.java).apply {
                        action = MusicLyricsService.ACTION_PLAY_QUEUE_INDEX
                        putExtra("index", idx)
                    })
                }
                updateAll(context)
            }
            ACTION_STOP -> {
                try {
                    context.startService(Intent(context, MusicLyricsService::class.java).apply {
                        action = MusicLyricsService.ACTION_STOP
                    })
                } catch (_: Exception) {
                }
                updateAll(context)
            }
            ACTION_REFRESH -> updateAll(context)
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
            return String.format("%d:%02d", m, s)
        }

        private fun withAlpha(color: Int, opacity: Float): Int {
            val a = (opacity.coerceIn(0f, 1f) * 255f).toInt().coerceIn(0, 255)
            return Color.argb(a, Color.red(color), Color.green(color), Color.blue(color))
        }

        /**
         * Renders the exact sleek frosted-glass card matching 1000107468.jpg:
         * - Dark translucent glass base (or blended custom gradient / rainbow)
         * - Diagonal glass sheen reflection
         * - Glowing cyan-to-purple-to-pink neon rounded border
         */
        private fun buildGlassCardBackground(
            color1: Int,
            color2: Int,
            rainbow: Boolean,
            opacity: Float,
            useDarkGlass: Boolean,
            targetW: Int = 760,
            targetH: Int = 520,
            cornerRadiusPx: Float = 54f
        ): Bitmap {
            val bmp = Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val rect = RectF(4f, 4f, targetW - 4f, targetH - 4f)
            val clipPath = Path().apply {
                addRoundRect(rect, cornerRadiusPx, cornerRadiusPx, Path.Direction.CW)
            }

            canvas.save()
            canvas.clipPath(clipPath)

            // Base fill
            val baseColors = when {
                rainbow -> intArrayOf(
                    withAlpha(0xFFFF3B7F.toInt(), opacity),
                    withAlpha(0xFF8B5CF6.toInt(), opacity),
                    withAlpha(0xFF06B6D4.toInt(), opacity),
                    withAlpha(0xFF10B981.toInt(), opacity),
                    withAlpha(0xFFF59E0B.toInt(), opacity)
                )
                useDarkGlass -> intArrayOf(
                    withAlpha(0xFF212633.toInt(), opacity),
                    withAlpha(0xFF191926.toInt(), opacity),
                    withAlpha(0xFF241B2E.toInt(), opacity)
                )
                else -> intArrayOf(
                    withAlpha(color1, opacity),
                    withAlpha(color2, opacity)
                )
            }
            val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, 0f, targetW.toFloat(), targetH.toFloat(),
                    baseColors, null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawRect(rect, bgPaint)

            // Soft cyan top-left & pink bottom-right inner ambient glows (like 1000107468.jpg)
            val cyanGlow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(
                    targetW * 0.14f, targetH * 0.12f, targetW * 0.42f,
                    intArrayOf(Color.argb((68 * opacity).toInt(), 34, 211, 238), Color.TRANSPARENT),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawRect(rect, cyanGlow)

            val pinkGlow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(
                    targetW * 0.88f, targetH * 0.86f, targetW * 0.44f,
                    intArrayOf(Color.argb((74 * opacity).toInt(), 236, 72, 153), Color.TRANSPARENT),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawRect(rect, pinkGlow)

            // Diagonal glass sheen highlight across card
            val sheenPath = Path().apply {
                moveTo(0f, 0f)
                lineTo(targetW * 0.62f, 0f)
                lineTo(targetW * 0.30f, targetH.toFloat())
                lineTo(0f, targetH.toFloat())
                close()
            }
            val sheenPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, 0f, targetW * 0.62f, targetH.toFloat(),
                    intArrayOf(
                        Color.argb(36, 255, 255, 255),
                        Color.argb(12, 255, 255, 255),
                        Color.TRANSPARENT
                    ),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawPath(sheenPath, sheenPaint)

            // Subtle frosted inner panel at bottom for Up-Next queue
            val queueRect = RectF(34f, targetH * 0.675f, targetW - 34f, targetH - 30f)
            val queueFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(58, 255, 255, 255)
            }
            canvas.drawRoundRect(queueRect, 30f, 30f, queueFill)
            val queueStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2f
                color = Color.argb(65, 255, 255, 255)
            }
            canvas.drawRoundRect(queueRect, 30f, 30f, queueStroke)

            canvas.restore()

            // Glowing neon cyan -> purple -> pink outer border
            val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 4.2f
                shader = LinearGradient(
                    0f, 0f, targetW.toFloat(), targetH.toFloat(),
                    intArrayOf(
                        Color.argb(215, 103, 232, 249),
                        Color.argb(190, 168, 85, 247),
                        Color.argb(225, 244, 114, 182)
                    ),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawRoundRect(rect, cornerRadiusPx, cornerRadiusPx, borderPaint)

            return bmp
        }

        /**
         * Crisp glowing pink circular Play/Pause button matching 1000107468.jpg.
         */
        private fun buildGlowingPlayButton(isPlaying: Boolean, sizePx: Int = 156): Bitmap {
            val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val cx = sizePx / 2f
            val cy = sizePx / 2f

            // Soft outer neon pink halo
            val haloPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(
                    cx, cy, cx,
                    intArrayOf(
                        Color.argb(170, 255, 64, 129),
                        Color.argb(95, 236, 72, 153),
                        Color.TRANSPARENT
                    ),
                    floatArrayOf(0.35f, 0.72f, 1.0f),
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawCircle(cx, cy, cx, haloPaint)

            // Main pink gradient circle
            val radius = sizePx * 0.34f
            val circlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    cx - radius, cy - radius, cx + radius, cy + radius,
                    intArrayOf(0xFFFF6BA8.toInt(), 0xFFFF2F7A.toInt()),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawCircle(cx, cy, radius, circlePaint)

            // Subtle white glossy rim
            val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2.5f
                color = Color.argb(120, 255, 255, 255)
            }
            canvas.drawCircle(cx, cy, radius - 1f, rimPaint)

            // Crisp white Pause/Play glyph
            val iconPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                style = Paint.Style.FILL
            }
            if (isPlaying) {
                val barW = radius * 0.24f
                val barH = radius * 0.78f
                val gap = radius * 0.16f
                canvas.drawRoundRect(
                    RectF(cx - gap - barW, cy - barH / 2f, cx - gap, cy + barH / 2f),
                    6f, 6f, iconPaint
                )
                canvas.drawRoundRect(
                    RectF(cx + gap, cy - barH / 2f, cx + gap + barW, cy + barH / 2f),
                    6f, 6f, iconPaint
                )
            } else {
                val tri = Path().apply {
                    moveTo(cx - radius * 0.22f, cy - radius * 0.42f)
                    lineTo(cx + radius * 0.42f, cy)
                    lineTo(cx - radius * 0.22f, cy + radius * 0.42f)
                    close()
                }
                canvas.drawPath(tri, iconPaint)
            }
            return bmp
        }

        /**
         * Crisp glowing placeholder album tile when a song has no embedded cover art.
         */
        private fun buildDefaultAlbumArt(sizePx: Int = 184, cornerPx: Float = 36f): Bitmap {
            val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val rect = RectF(2f, 2f, sizePx - 2f, sizePx - 2f)
            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, 0f, sizePx.toFloat(), sizePx.toFloat(),
                    intArrayOf(0xFF4ADEDE.toInt(), 0xFFA855F7.toInt(), 0xFFEC4899.toInt()),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawRoundRect(rect, cornerPx, cornerPx, fill)

            val notePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = sizePx * 0.56f
                textAlign = Paint.Align.CENTER
                isFakeBoldText = true
            }
            val fm = notePaint.fontMetrics
            val textY = sizePx / 2f - (fm.ascent + fm.descent) / 2f
            canvas.drawText("♪", sizePx / 2f, textY, notePaint)

            val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 3f
                color = Color.argb(140, 255, 255, 255)
            }
            canvas.drawRoundRect(rect, cornerPx, cornerPx, stroke)
            return bmp
        }

        private fun buildSmallPlayBadge(sizePx: Int = 56): Bitmap {
            val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val rect = RectF(0f, 0f, sizePx.toFloat(), sizePx.toFloat())
            val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f, 0f, sizePx.toFloat(), sizePx.toFloat(),
                    intArrayOf(0xFF38BDF8.toInt(), 0xFFA855F7.toInt(), 0xFFEC4899.toInt()),
                    null, Shader.TileMode.CLAMP
                )
            }
            canvas.drawRoundRect(rect, 14f, 14f, bg)
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
            val cx = sizePx / 2f
            val cy = sizePx / 2f
            val tri = Path().apply {
                moveTo(cx - 7f, cy - 10f)
                lineTo(cx + 11f, cy)
                lineTo(cx - 7f, cy + 10f)
                close()
            }
            canvas.drawPath(tri, p)
            return bmp
        }

        private fun loadAlbumArt(path: String, sizePx: Int = 184, cornerPx: Float = 36f): Bitmap? {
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
                val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 3.5f
                    shader = LinearGradient(
                        0f, 0f, sizePx.toFloat(), sizePx.toFloat(),
                        intArrayOf(0xFF67E8F9.toInt(), 0xFFEC4899.toInt()),
                        null, Shader.TileMode.CLAMP
                    )
                }
                canvas.drawRoundRect(RectF(2f, 2f, sizePx - 2f, sizePx - 2f), cornerPx, cornerPx, border)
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

            val musicBg = widgetPrefs.getString("musicWidgetStyle", "glass") ?: "glass"
            val musicBgImagePath = widgetPrefs.getString("musicBgImagePath", null)
            val bgDim = widgetPrefs.getFloat("musicBgDim", 0.35f)
            val color1 = widgetPrefs.getInt("musicColor1", 0xFF7C4DFF.toInt())
            val color2 = widgetPrefs.getInt("musicColor2", 0xFFEC4899.toInt())
            val rainbow = widgetPrefs.getBoolean("musicRainbow", false)
            val bgOpacity = widgetPrefs.getFloat("musicBgOpacity", 0.88f)

            val views = RemoteViews(context.packageName, R.layout.music_widget)

            val photoBitmap = StudioWidgetProvider.loadRoundedBackground(
                path = musicBgImagePath,
                targetW = 760,
                targetH = 520,
                cornerRadiusPx = 54f,
                scrimOpacity = bgDim
            )

            if (photoBitmap != null) {
                views.setInt(R.id.music_widget_root, "setBackgroundResource", R.drawable.widget_bg_transparent)
                views.setImageViewBitmap(R.id.widget_bg_image, photoBitmap)
                views.setViewVisibility(R.id.widget_bg_image, View.VISIBLE)
            } else {
                val useDarkGlass = (musicBg == "glass" || musicBg == "clear_glass" || musicBg == "transparent" || musicBg == "dark") && !rainbow
                val gradBmp = buildGlassCardBackground(
                    color1 = color1,
                    color2 = color2,
                    rainbow = rainbow,
                    opacity = bgOpacity.coerceAtLeast(0.70f),
                    useDarkGlass = useDarkGlass
                )
                views.setInt(R.id.music_widget_root, "setBackgroundResource", R.drawable.widget_bg_transparent)
                views.setImageViewBitmap(R.id.widget_bg_image, gradBmp)
                views.setViewVisibility(R.id.widget_bg_image, View.VISIBLE)
            }

            // Rounded album cover (or glowing cyan-purple-pink default note tile)
            val coverBmp = loadAlbumArt(currentPath) ?: buildDefaultAlbumArt()
            views.setImageViewBitmap(R.id.music_widget_cover, coverBmp)
            views.setViewVisibility(R.id.music_widget_cover, View.VISIBLE)
            views.setViewVisibility(R.id.music_widget_icon, View.GONE)

            // Crisp glowing pink Play/Pause button
            views.setImageViewBitmap(R.id.music_widget_play_img, buildGlowingPlayButton(isPlaying))

            val displayTitle = if (title.isNotBlank()) title else "Style Home • Music"
            val displayLyric = when {
                lyric.isNotBlank() -> lyric
                isPlaying -> "♪ Now Playing..."
                else -> "Tap to play your songs"
            }

            views.setTextViewText(R.id.music_widget_title, displayTitle)
            views.setTextViewText(R.id.music_widget_lyric, displayLyric)
            views.setTextColor(R.id.music_widget_title, Color.WHITE)
            views.setTextColor(R.id.music_widget_lyric, Color.parseColor("#D8FFFFFF"))

            // Progress Bar
            val progressVal = if (durMs > 0) {
                ((posMs.toLong() * 1000L) / durMs.toLong()).toInt().coerceIn(0, 1000)
            } else 0
            views.setProgressBar(R.id.music_widget_progress, 1000, progressVal, false)
            views.setTextViewText(R.id.music_widget_pos, fmtTime(posMs))
            views.setTextViewText(R.id.music_widget_dur, fmtTime(durMs))

            // Shuffle & Repeat colors
            views.setTextColor(
                R.id.music_widget_shuffle_btn,
                if (shuffle) Color.parseColor("#FF5AC8") else Color.parseColor("#E6FFFFFF")
            )
            views.setTextViewText(
                R.id.music_widget_repeat_btn,
                if (repeatMode == "one") "🔂" else "🔁"
            )
            views.setTextColor(
                R.id.music_widget_repeat_btn,
                if (repeatMode == "off") Color.parseColor("#E6FFFFFF") else Color.parseColor("#22D3EE")
            )

            // Small gradient play badges for Up-Next rows
            val smallBadge = buildSmallPlayBadge()
            views.setImageViewBitmap(R.id.music_widget_next_badge_1, smallBadge)
            views.setImageViewBitmap(R.id.music_widget_next_badge_2, smallBadge)

            // Smart auto-advancing Up-Next Queue (2 tracks)
            val queue = try {
                JSONArray(musicPrefs.getString("songQueueJson", "[]") ?: "[]")
            } catch (_: Exception) {
                JSONArray()
            }
            if (queue.length() >= 1) {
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
                    next1Obj?.optString("title", "Up Next") ?: "Up Next"
                )
                views.setOnClickPendingIntent(
                    R.id.music_widget_next_row_1,
                    PendingIntent.getBroadcast(
                        context, 800 + appWidgetId,
                        Intent(context, MusicWidgetProvider::class.java).apply {
                            action = ACTION_PLAY_QUEUE_INDEX
                            putExtra("index", next1Idx)
                        },
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                )

                if (queue.length() >= 2) {
                    val next2Idx = (curIdx + 2) % queue.length()
                    val next2Obj = queue.optJSONObject(next2Idx)
                    views.setViewVisibility(R.id.music_widget_next_row_2, View.VISIBLE)
                    views.setTextViewText(
                        R.id.music_widget_next_title_2,
                        next2Obj?.optString("title", "Next Track") ?: "Next Track"
                    )
                    views.setOnClickPendingIntent(
                        R.id.music_widget_next_row_2,
                        PendingIntent.getBroadcast(
                            context, 900 + appWidgetId,
                            Intent(context, MusicWidgetProvider::class.java).apply {
                                action = ACTION_PLAY_QUEUE_INDEX
                                putExtra("index", next2Idx)
                            },
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                    )
                } else {
                    views.setViewVisibility(R.id.music_widget_next_row_2, View.GONE)
                }
            } else {
                views.setViewVisibility(R.id.music_widget_queue, View.VISIBLE)
                views.setViewVisibility(R.id.music_widget_next_row_1, View.VISIBLE)
                views.setViewVisibility(R.id.music_widget_next_row_2, View.VISIBLE)
                views.setTextViewText(R.id.music_widget_next_title_1, "Add songs in app")
                views.setTextViewText(R.id.music_widget_next_title_2, "Queue will appear here")
            }

            // Open app on root/cover/text tap
            val openPending = PendingIntent.getActivity(
                context, 100 + appWidgetId,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.music_widget_root, openPending)
            views.setOnClickPendingIntent(R.id.music_widget_text_area, openPending)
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
                R.id.music_widget_play_img,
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
