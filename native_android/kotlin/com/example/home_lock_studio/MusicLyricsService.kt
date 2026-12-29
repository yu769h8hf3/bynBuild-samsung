package com.example.home_lock_studio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.MediaPlayer
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.media.session.MediaSession
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File

class MusicLyricsService : Service() {
    companion object {
        const val ACTION_PLAY = "com.example.home_lock_studio.MUSIC_PLAY"
        const val ACTION_TOGGLE = "com.example.home_lock_studio.MUSIC_TOGGLE"
        const val ACTION_STOP = "com.example.home_lock_studio.MUSIC_STOP"
        const val ACTION_SEEK = "com.example.home_lock_studio.MUSIC_SEEK"
        const val ACTION_FLOATING = "com.example.home_lock_studio.MUSIC_FLOATING"
        const val ACTION_OFFSET = "com.example.home_lock_studio.MUSIC_OFFSET"
        const val ACTION_STYLE = "com.example.home_lock_studio.MUSIC_STYLE"
        const val ACTION_REPEAT = "com.example.home_lock_studio.MUSIC_REPEAT"
        const val ACTION_SHUFFLE = "com.example.home_lock_studio.MUSIC_SHUFFLE"
        const val ACTION_NAV = "com.example.home_lock_studio.MUSIC_NAV"
        const val ACTION_PLAY_QUEUE_INDEX = "com.example.home_lock_studio.MUSIC_PLAY_QUEUE_INDEX"
        const val CHANNEL_ID = "music_lyrics_channel"
        const val NOTIF_ID = 4402

        @Volatile var isPlaying: Boolean = false
        @Volatile var positionMs: Int = 0
        @Volatile var durationMs: Int = 0
        @Volatile var currentTitle: String = ""
        @Volatile var currentPath: String = ""
        @Volatile var currentLyric: String = ""
        @Volatile var floatingEnabled: Boolean = false
        @Volatile var floatingTransparent: Boolean = true
        @Volatile var lyricOffsetMs: Int = 0
        @Volatile var repeatMode: String = "off" // off, one, all
        @Volatile var completedSeq: Int = 0
    }

    private data class LyricLine(val timeMs: Int, val text: String)

    private var player: MediaPlayer? = null
    private var mediaSession: MediaSession? = null
    private var lyricsLines: List<LyricLine> = emptyList()
    private var hasTimestamps: Boolean = false
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var windowManager: WindowManager
    private var floatingView: View? = null
    private var floatingLyricTv: TextView? = null
    private var floatingTitleTv: TextView? = null

    private val tickRunnable = object : Runnable {
        override fun run() {
            val p = player
            if (p != null) {
                try {
                    isPlaying = p.isPlaying
                    positionMs = p.currentPosition
                    durationMs = p.duration.coerceAtLeast(0)
                    updateCurrentLyric()
                } catch (_: Exception) {
                }
            }
            if (isPlaying || floatingEnabled) {
                handler.postDelayed(this, 450L)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        try {
            mediaSession = MediaSession(this, "StyleHomeMusic").apply {
                isActive = true
            }
        } catch (_: Exception) {
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PLAY -> {
                val path = intent.getStringExtra("path") ?: return START_NOT_STICKY
                val title = intent.getStringExtra("title") ?: "أغنية"
                val lyrics = intent.getStringExtra("lyrics") ?: ""
                startForegroundSafe(title)
                playFile(path, title, lyrics)
            }
            ACTION_TOGGLE -> {
                togglePlayback()
            }
            ACTION_SEEK -> {
                val ms = intent.getIntExtra("ms", 0)
                try {
                    player?.seekTo(ms.coerceAtLeast(0))
                    positionMs = ms
                    updateCurrentLyric()
                } catch (_: Exception) {
                }
            }
            ACTION_FLOATING -> {
                val enabled = intent.getBooleanExtra("enabled", false)
                floatingEnabled = enabled
                saveMusicPrefs()
                if (enabled) {
                    startForegroundSafe(currentTitle.ifBlank { "كلمات الأغنية" })
                    showFloatingLyrics()
                    handler.removeCallbacks(tickRunnable)
                    handler.post(tickRunnable)
                } else {
                    hideFloatingLyrics()
                }
            }
            ACTION_OFFSET -> {
                lyricOffsetMs = intent.getIntExtra("offsetMs", 0).coerceIn(-15000, 15000)
                updateCurrentLyric()
            }
            ACTION_STYLE -> {
                floatingTransparent = intent.getBooleanExtra("transparent", true)
                applyFloatingStyle()
            }
            ACTION_REPEAT -> {
                repeatMode = intent.getStringExtra("mode") ?: "off"
                try {
                    player?.isLooping = (repeatMode == "one")
                } catch (_: Exception) {
                }
                saveMusicPrefs()
            }
            ACTION_SHUFFLE -> {
                val prefs = getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                val nextShuffle = if (intent.hasExtra("enabled")) {
                    intent.getBooleanExtra("enabled", false)
                } else {
                    !prefs.getBoolean("shuffle", false)
                }
                prefs.edit().putBoolean("shuffle", nextShuffle).apply()
                saveMusicPrefs()
            }
            ACTION_NAV -> {
                val dir = intent.getIntExtra("dir", 1)
                if (!playRelativeFromQueue(dir)) {
                    saveMusicPrefs()
                }
            }
            ACTION_PLAY_QUEUE_INDEX -> {
                val idx = intent.getIntExtra("index", -1)
                if (idx >= 0) {
                    playQueueIndex(idx)
                }
            }
            ACTION_STOP -> {
                stopPlayback()
                hideFloatingLyrics()
                stopSelf()
                return START_NOT_STICKY
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        super.onDestroy()
        handler.removeCallbacksAndMessages(null)
        stopPlayback()
        hideFloatingLyrics()
        try {
            mediaSession?.release()
        } catch (_: Exception) {
        }
        mediaSession = null
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun playFile(path: String, title: String, rawLyrics: String) {
        if (!File(path).exists()) return
        try {
            player?.release()
        } catch (_: Exception) {
        }
        currentTitle = title
        currentPath = path
        parseLyrics(rawLyrics)
        currentLyric = lyricsLines.firstOrNull()?.text ?: ""

        player = MediaPlayer().apply {
            setDataSource(path)
            isLooping = (repeatMode == "one")
            setOnCompletionListener {
                if (repeatMode == "one") {
                    try {
                        seekTo(0)
                        start()
                        MusicLyricsService.isPlaying = true
                    } catch (_: Exception) {
                    }
                } else {
                    val advanced = if (repeatMode == "all" || repeatMode == "off") {
                        playRelativeFromQueue(1, allowWrap = (repeatMode == "all"))
                    } else false
                    if (!advanced) {
                        MusicLyricsService.isPlaying = false
                        positionMs = 0
                        completedSeq++
                        saveMusicPrefs()
                    }
                }
            }
            prepare()
            start()
        }
        isPlaying = true
        durationMs = player?.duration ?: 0
        positionMs = 0
        saveMusicPrefs()
        updateMediaNotification()
        if (floatingEnabled) showFloatingLyrics()
        handler.removeCallbacks(tickRunnable)
        handler.post(tickRunnable)
    }

    private fun togglePlayback() {
        val p = player ?: return
        try {
            if (p.isPlaying) {
                p.pause()
                isPlaying = false
            } else {
                p.start()
                isPlaying = true
                handler.removeCallbacks(tickRunnable)
                handler.post(tickRunnable)
            }
            saveMusicPrefs()
            updateMediaNotification()
        } catch (_: Exception) {
        }
    }

    private fun stopPlayback() {
        isPlaying = false
        positionMs = 0
        durationMs = 0
        currentLyric = ""
        try {
            player?.stop()
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        saveMusicPrefs()
    }

    private fun parseLyrics(raw: String) {
        val lrcRegex = Regex("""\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?](.*)""")
        val stamped = mutableListOf<LyricLine>()
        val plain = mutableListOf<LyricLine>()

        for (line in raw.lines()) {
            val trimmed = line.trim()
            if (trimmed.isEmpty()) continue
            val m = lrcRegex.matchEntire(trimmed)
            if (m != null) {
                val min = m.groupValues[1].toIntOrNull() ?: 0
                val sec = m.groupValues[2].toIntOrNull() ?: 0
                val fracStr = m.groupValues[3]
                val ms = when (fracStr.length) {
                    1 -> (fracStr.toIntOrNull() ?: 0) * 100
                    2 -> (fracStr.toIntOrNull() ?: 0) * 10
                    3 -> fracStr.toIntOrNull() ?: 0
                    else -> 0
                }
                val text = m.groupValues[4].trim()
                if (text.isNotEmpty()) {
                    stamped.add(LyricLine(min * 60000 + sec * 1000 + ms, text))
                }
            } else {
                plain.add(LyricLine(0, trimmed))
            }
        }

        if (stamped.isNotEmpty()) {
            hasTimestamps = true
            lyricsLines = stamped.sortedBy { it.timeMs }
        } else {
            hasTimestamps = false
            lyricsLines = plain
        }
    }

    private fun updateCurrentLyric() {
        if (lyricsLines.isEmpty()) {
            currentLyric = ""
        } else if (hasTimestamps) {
            val effPos = (positionMs + lyricOffsetMs).coerceAtLeast(0)
            var active = lyricsLines.first().text
            for (line in lyricsLines) {
                if (effPos >= line.timeMs) active = line.text else break
            }
            currentLyric = active
        } else if (durationMs > 0) {
            val effPos = (positionMs + lyricOffsetMs).coerceIn(0, durationMs)
            val idx = ((effPos.toFloat() / durationMs) * lyricsLines.size)
                .toInt()
                .coerceIn(0, lyricsLines.lastIndex)
            currentLyric = lyricsLines[idx].text
        } else {
            currentLyric = lyricsLines.first().text
        }

        floatingTitleTv?.text = currentTitle.ifBlank { "ستايل هوم" }
        floatingLyricTv?.text = currentLyric.ifBlank { "♪ أضف كلمات الأغنية من التطبيق" }
        saveMusicPrefs()
    }

    private fun readQueue(): org.json.JSONArray {
        return try {
            val raw = getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                .getString("songQueueJson", "[]") ?: "[]"
            org.json.JSONArray(raw)
        } catch (_: Exception) {
            org.json.JSONArray()
        }
    }

    private fun currentQueueIndex(arr: org.json.JSONArray): Int {
        if (arr.length() == 0) return -1
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val p = obj.optString("path", "")
            val t = obj.optString("title", "")
            if (currentPath.isNotBlank() && p == currentPath) return i
            if (currentTitle.isNotBlank() && t == currentTitle) return i
        }
        return -1
    }

    private fun playQueueIndex(idx: Int): Boolean {
        val arr = readQueue()
        if (idx < 0 || idx >= arr.length()) return false
        val obj = arr.optJSONObject(idx) ?: return false
        val path = obj.optString("path", "")
        val title = obj.optString("title", "أغنية")
        val lyrics = obj.optString("lyrics", "")
        if (path.isBlank() || !File(path).exists()) return false
        startForegroundSafe(title)
        playFile(path, title, lyrics)
        return true
    }

    private fun playRelativeFromQueue(dir: Int, allowWrap: Boolean = true): Boolean {
        val arr = readQueue()
        if (arr.length() == 0) return false
        if (arr.length() == 1) return if (allowWrap) playQueueIndex(0) else false
        val cur = currentQueueIndex(arr)
        val shuffle = getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
            .getBoolean("shuffle", false)
        val next = when {
            shuffle -> {
                var r = (Math.random() * arr.length()).toInt().coerceIn(0, arr.length() - 1)
                if (r == cur) r = (cur + 1) % arr.length()
                r
            }
            dir < 0 -> if (cur <= 0) arr.length() - 1 else cur - 1
            else -> {
                val cand = cur + 1
                if (cand >= arr.length()) {
                    if (allowWrap) 0 else return false
                } else cand
            }
        }
        return playQueueIndex(next)
    }

    private fun saveMusicPrefs() {
        val prefs = getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("isPlaying", isPlaying)
            .putBoolean("floatingEnabled", floatingEnabled)
            .putInt("positionMs", positionMs)
            .putInt("durationMs", durationMs)
            .putString("repeatMode", repeatMode)
            .putString("currentTitle", currentTitle)
            .putString("currentPath", currentPath)
            .putString("currentLyric", currentLyric)
            .apply()
        try {
            MusicWidgetProvider.updateAll(this)
        } catch (_: Exception) {
        }
    }

    private fun showFloatingLyrics() {
        if (floatingView != null) {
            floatingTitleTv?.text = currentTitle.ifBlank { "ستايل هوم" }
            floatingLyricTv?.text = currentLyric.ifBlank { "♪ أضف كلمات الأغنية من التطبيق" }
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            return
        }

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(34, 18, 34, 18)
            background = GradientDrawable().apply {
                setColor(Color.argb(185, 16, 16, 26))
                cornerRadius = 42f
                setStroke(2, Color.argb(110, 124, 77, 255))
            }
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val titleTv = TextView(this).apply {
            text = currentTitle.ifBlank { "ستايل هوم" }
            setTextColor(Color.parseColor("#B39DDB"))
            textSize = 11f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(0, 0, 16, 0)
        }
        floatingTitleTv = titleTv

        val closeTv = TextView(this).apply {
            text = "✕"
            setTextColor(Color.WHITE)
            textSize = 12f
            setPadding(12, 0, 12, 0)
            setOnClickListener {
                floatingEnabled = false
                saveMusicPrefs()
                hideFloatingLyrics()
            }
        }

        header.addView(titleTv)
        header.addView(closeTv)

        val lyricTv = TextView(this).apply {
            text = currentLyric.ifBlank { "♪ أضف كلمات الأغنية من التطبيق" }
            setTextColor(Color.WHITE)
            textSize = 15f
            gravity = Gravity.CENTER
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(0, 6, 0, 0)
        }
        floatingLyricTv = lyricTv

        container.addView(header)
        container.addView(lyricTv)

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        applyFloatingStyle()
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = 180
        }

        var initialY = 0
        var touchY = 0f
        container.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialY = params.y
                    touchY = event.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    params.y = (initialY + (event.rawY - touchY).toInt()).coerceAtLeast(40)
                    try {
                        windowManager.updateViewLayout(container, params)
                    } catch (_: Exception) {
                    }
                    true
                }
                else -> false
            }
        }

        try {
            windowManager.addView(container, params)
            floatingView = container
        } catch (_: Exception) {
            floatingView = null
        }
    }

    private fun applyFloatingStyle() {
        val v = floatingView as? LinearLayout ?: return
        if (floatingTransparent) {
            v.background = GradientDrawable().apply {
                setColor(Color.TRANSPARENT)
                cornerRadius = 32f
            }
            floatingLyricTv?.setShadowLayer(8f, 0f, 2f, Color.argb(210, 0, 0, 0))
            floatingTitleTv?.setShadowLayer(6f, 0f, 1f, Color.argb(190, 0, 0, 0))
        } else {
            v.background = GradientDrawable().apply {
                setColor(Color.argb(185, 16, 16, 26))
                cornerRadius = 42f
                setStroke(2, Color.argb(110, 124, 77, 255))
            }
            floatingLyricTv?.setShadowLayer(0f, 0f, 0f, Color.TRANSPARENT)
            floatingTitleTv?.setShadowLayer(0f, 0f, 0f, Color.TRANSPARENT)
        }
    }

    private fun hideFloatingLyrics() {
        val v = floatingView ?: return
        floatingView = null
        floatingLyricTv = null
        floatingTitleTv = null
        try {
            windowManager.removeView(v)
        } catch (_: Exception) {
        }
    }

    private fun loadNotifAlbumArt(): Bitmap? {
        if (currentPath.isBlank() || !File(currentPath).exists()) return null
        val mmr = MediaMetadataRetriever()
        return try {
            mmr.setDataSource(currentPath)
            val bytes = mmr.embeddedPicture ?: return null
            val raw = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
            Bitmap.createScaledBitmap(raw, 256, 256, true)
        } catch (_: Exception) {
            null
        } finally {
            try { mmr.release() } catch (_: Exception) {}
        }
    }

    private fun buildMediaNotification(title: String): Notification {
        val openPending = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val prevPending = PendingIntent.getService(
            this, 10,
            Intent(this, MusicLyricsService::class.java).apply {
                action = ACTION_NAV
                putExtra("dir", -1)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val togglePending = PendingIntent.getService(
            this, 11,
            Intent(this, MusicLyricsService::class.java).apply { action = ACTION_TOGGLE },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val nextPending = PendingIntent.getService(
            this, 12,
            Intent(this, MusicLyricsService::class.java).apply {
                action = ACTION_NAV
                putExtra("dir", 1)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val subtitle = currentLyric.ifBlank {
            if (isPlaying) "Style Home • Playing" else "Style Home • Paused"
        }

        builder
            .setContentTitle(title.ifBlank { "Style Home • Music" })
            .setContentText(subtitle)
            .setSmallIcon(if (isPlaying) android.R.drawable.ic_media_play else android.R.drawable.ic_media_pause)
            .setContentIntent(openPending)
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        loadNotifAlbumArt()?.let { builder.setLargeIcon(it) }

        @Suppress("DEPRECATION")
        builder.addAction(android.R.drawable.ic_media_previous, "Previous", prevPending)
        @Suppress("DEPRECATION")
        builder.addAction(
            if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
            if (isPlaying) "Pause" else "Play",
            togglePending
        )
        @Suppress("DEPRECATION")
        builder.addAction(android.R.drawable.ic_media_next, "Next", nextPending)

        val style = Notification.MediaStyle().setShowActionsInCompactView(0, 1, 2)
        mediaSession?.sessionToken?.let { style.setMediaSession(it) }
        builder.setStyle(style)

        return builder.build()
    }

    private fun updateMediaNotification() {
        try {
            val nm = getSystemService(NotificationManager::class.java)
            nm.notify(NOTIF_ID, buildMediaNotification(currentTitle))
        } catch (_: Exception) {
        }
    }

    private fun startForegroundSafe(title: String) {
        val notif = buildMediaNotification(title)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "مشغّل الأغاني والكلمات",
                NotificationManager.IMPORTANCE_LOW
            )
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }
}
