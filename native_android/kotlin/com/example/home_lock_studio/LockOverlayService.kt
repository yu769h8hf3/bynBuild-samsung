package com.example.home_lock_studio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class LockOverlayService : Service() {
    companion object {
        const val ACTION_START = "com.example.home_lock_studio.START_OVERLAY"
        const val ACTION_STOP = "com.example.home_lock_studio.STOP_OVERLAY"
        const val ACTION_PREVIEW = "com.example.home_lock_studio.PREVIEW_OVERLAY"
        const val CHANNEL_ID = "lock_overlay_channel"
        const val NOTIF_ID = 4401

        @Volatile
        var isRunning = false
    }

    private lateinit var windowManager: WindowManager
    private var overlayView: View? = null
    private val handler = Handler(Looper.getMainLooper())
    private var clockTextView: TextView? = null
    private var dateTextView: TextView? = null
    private var bgBitmap: Bitmap? = null

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF, Intent.ACTION_SCREEN_ON -> {
                    handler.postDelayed({ showOverlay() }, 120)
                }
            }
        }
    }

    private val tickRunnable = object : Runnable {
        override fun run() {
            updateClockText()
            if (overlayView != null) {
                val prefs = getSharedPreferences("studio_lock_prefs", Context.MODE_PRIVATE)
                val showSeconds = prefs.getBoolean("showSeconds", false)
                handler.postDelayed(this, if (showSeconds) 1000L else 10000L)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        registerReceiver(screenReceiver, filter)
        isRunning = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                hideOverlay()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_PREVIEW -> {
                startAsForeground()
                showOverlay()
                return START_STICKY
            }
            else -> {
                startAsForeground()
                return START_STICKY
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        hideOverlay()
        try {
            unregisterReceiver(screenReceiver)
        } catch (_: Exception) {
        }
        handler.removeCallbacksAndMessages(null)
        bgBitmap?.recycle()
        bgBitmap = null
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startAsForeground() {
        val openIntent = Intent(this, MainActivity::class.java)
        val pending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setContentTitle("شاشة قفل ستايل هوم مفعّلة")
            .setContentText("اسحب لأعلى على شاشة القفل لفتح الجهاز")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentIntent(pending)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, notification)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "شاشة القفل المخصصة",
                NotificationManager.IMPORTANCE_LOW
            )
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }

    private fun showOverlay() {
        if (overlayView != null) {
            updateClockText()
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !android.provider.Settings.canDrawOverlays(this)) {
            return
        }

        val prefs = getSharedPreferences("studio_lock_prefs", Context.MODE_PRIVATE)
        val bgPath = prefs.getString("bgPath", null)
        val clockStyle = prefs.getString("clockStyle", "stacked") ?: "stacked"
        val clockSize = prefs.getFloat("clockSize", 52f)
        val clockY = prefs.getFloat("clockY", 0.08f).coerceIn(0.04f, 0.72f)
        val scrimOpacity = prefs.getFloat("scrimOpacity", 0.22f).coerceIn(0f, 0.65f)
        val clockColor = prefs.getInt("clockColor", Color.WHITE)
        val showDate = prefs.getBoolean("showDate", true)
        val showLogo = prefs.getBoolean("showLogo", true)
        val logoIcon = prefs.getString("logoIcon", "✦") ?: "✦"
        val logoText = prefs.getString("logoText", "ستايل هوم") ?: "ستايل هوم"
        val notifStyle = prefs.getString("notificationStyle", "compact") ?: "compact"

        val root = FrameLayout(this)

        val bgView = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }
        val decoded = if (!bgPath.isNullOrBlank() && File(bgPath).exists()) {
            try {
                BitmapFactory.decodeFile(bgPath)
            } catch (_: Exception) {
                null
            }
        } else {
            null
        }
        if (decoded != null) {
            bgBitmap?.recycle()
            bgBitmap = decoded
            bgView.setImageBitmap(decoded)
        } else {
            bgView.background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#0F1028"), Color.parseColor("#2B1B4E"), Color.parseColor("#090D1A"))
            )
        }
        root.addView(bgView)

        val scrim = View(this).apply {
            setBackgroundColor(Color.argb((scrimOpacity * 255).toInt(), 0, 0, 0))
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }
        root.addView(scrim)

        val screenH = resources.displayMetrics.heightPixels
        val topPadding = (screenH * (0.04f + clockY * 0.72f)).toInt()

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(48, topPadding, 48, 100)
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }

        if (showLogo) {
            val badge = TextView(this).apply {
                text = if (logoText.isNotBlank()) "$logoIcon  $logoText" else logoIcon
                setTextColor(Color.WHITE)
                textSize = 14f
                setPadding(36, 12, 36, 12)
                background = GradientDrawable().apply {
                    setColor(Color.argb(85, 0, 0, 0))
                    cornerRadius = 50f
                    setStroke(2, Color.argb(80, 255, 255, 255))
                }
            }
            content.addView(badge)
        }

        val clock = TextView(this).apply {
            setTextColor(if (clockStyle == "neon") Color.WHITE else clockColor)
            textSize = when (clockStyle) {
                "stacked" -> clockSize * 1.12f
                "glassPill", "compactBadge" -> clockSize * 0.80f
                else -> clockSize * 0.90f
            }
            gravity = Gravity.CENTER
            includeFontPadding = false
            setLineSpacing(0f, 0.85f)
            typeface = when (clockStyle) {
                "minimal" -> Typeface.create("sans-serif-thin", Typeface.NORMAL)
                "serifClassic" -> Typeface.create(Typeface.SERIF, Typeface.BOLD_ITALIC)
                else -> Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            setShadowLayer(
                if (clockStyle == "neon") 32f else 16f,
                0f,
                4f,
                if (clockStyle == "neon") clockColor else Color.argb(180, 0, 0, 0)
            )
            if (clockStyle == "glassPill" || clockStyle == "compactBadge") {
                setPadding(44, 18, 44, 18)
                background = GradientDrawable().apply {
                    setColor(if (clockStyle == "glassPill") Color.argb(95, 0, 0, 0) else Color.argb(75, Color.red(clockColor), Color.green(clockColor), Color.blue(clockColor)))
                    cornerRadius = if (clockStyle == "glassPill") 80f else 28f
                    setStroke(3, clockColor)
                }
                val lp = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { topMargin = 20 }
                layoutParams = lp
            } else {
                setPadding(0, 22, 0, 10)
            }
        }
        clockTextView = clock
        content.addView(clock)

        if (showDate) {
            val dateTv = TextView(this).apply {
                setTextColor(clockColor)
                alpha = 0.9f
                textSize = 15f
                gravity = Gravity.CENTER
                setShadowLayer(8f, 0f, 2f, Color.argb(160, 0, 0, 0))
                setPadding(0, 8, 0, 0)
            }
            dateTextView = dateTv
            content.addView(dateTv)
        }

        if (notifStyle != "hidden") {
            val notifBox = TextView(this).apply {
                text = when (notifStyle) {
                    "icons" -> "●  ●  ●"
                    "detailed" -> "شاشة القفل المخصصة مفعّلة\nاسحب لأعلى لفتح الهاتف"
                    else -> "اسحب لأعلى لفتح شاشة القفل"
                }
                setTextColor(Color.WHITE)
                textSize = if (notifStyle == "icons") 14f else 13f
                gravity = Gravity.CENTER
                setPadding(42, 20, 42, 20)
                background = GradientDrawable().apply {
                    setColor(Color.argb(75, 0, 0, 0))
                    cornerRadius = 40f
                    setStroke(2, Color.argb(60, 255, 255, 255))
                }
                val lp = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { topMargin = 32 }
                layoutParams = lp
            }
            content.addView(notifBox)
        }

        val spacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(0, 0, 1f)
        }
        content.addView(spacer)

        val unlockHint = TextView(this).apply {
            text = "⌃  اسحب لأعلى للفتح"
            setTextColor(Color.WHITE)
            textSize = 15f
            alpha = 0.9f
            setPadding(44, 18, 44, 18)
            background = GradientDrawable().apply {
                setColor(Color.argb(95, 0, 0, 0))
                cornerRadius = 50f
                setStroke(2, Color.argb(75, 255, 255, 255))
            }
        }
        content.addView(unlockHint)
        root.addView(content)

        var downY = 0f
        root.setOnTouchListener { v, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    downY = event.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dy = event.rawY - downY
                    if (dy < 0) {
                        v.translationY = dy * 0.6f
                        v.alpha = (1f + dy / 900f).coerceIn(0.35f, 1f)
                    }
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    val dy = event.rawY - downY
                    if (dy < -160f) {
                        hideOverlay()
                    } else {
                        v.animate().translationY(0f).alpha(1f).setDuration(180).start()
                    }
                    true
                }
                else -> false
            }
        }

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_FULLSCREEN,
            PixelFormat.TRANSLUCENT
        )

        try {
            windowManager.addView(root, params)
            overlayView = root
            updateClockText()
            handler.removeCallbacks(tickRunnable)
            handler.post(tickRunnable)
        } catch (_: Exception) {
            overlayView = null
        }
    }

    private fun updateClockText() {
        val prefs = getSharedPreferences("studio_lock_prefs", Context.MODE_PRIVATE)
        val clockStyle = prefs.getString("clockStyle", "stacked") ?: "stacked"
        val showSeconds = prefs.getBoolean("showSeconds", false)
        val now = Date()

        clockTextView?.text = when (clockStyle) {
            "stacked" -> SimpleDateFormat("HH\nmm", Locale.ENGLISH).format(now)
            "boldSplit" -> SimpleDateFormat("HH | mm", Locale.ENGLISH).format(now)
            else -> SimpleDateFormat(if (showSeconds) "HH:mm:ss" else "HH:mm", Locale.ENGLISH).format(now)
        }
        dateTextView?.text = SimpleDateFormat("EEEE، d MMMM", Locale("ar")).format(now)
    }

    private fun hideOverlay() {
        handler.removeCallbacks(tickRunnable)
        val view = overlayView ?: return
        overlayView = null
        clockTextView = null
        dateTextView = null
        try {
            windowManager.removeView(view)
        } catch (_: Exception) {
        }
    }
}
