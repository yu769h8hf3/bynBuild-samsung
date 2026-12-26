package com.example.home_lock_studio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs
import kotlin.math.sin

class RobotOverlayService : Service() {
    companion object {
        const val ACTION_START = "com.example.home_lock_studio.ROBOT_START"
        const val ACTION_UPDATE = "com.example.home_lock_studio.ROBOT_UPDATE"
        const val ACTION_SAY = "com.example.home_lock_studio.ROBOT_SAY"
        const val ACTION_STOP = "com.example.home_lock_studio.ROBOT_STOP"
        const val CHANNEL_ID = "robot_overlay_channel"
        const val NOTIF_ID = 4403

        @Volatile var isRunning: Boolean = false
    }

    private lateinit var windowManager: WindowManager
    private val handler = Handler(Looper.getMainLooper())
    private var rootView: LinearLayout? = null
    private var bubbleTv: TextView? = null
    private var actionsRow: LinearLayout? = null
    private var robotView: PetCanvasView? = null
    private var params: WindowManager.LayoutParams? = null

    private var shape: String = "robot"
    private var bodyColor: Int = Color.parseColor("#7C4DFF")
    private var bubbleBgColor: Int = Color.parseColor("#DD141422")
    private var botName: String = "روبو"
    private var roaming: Boolean = true
    private var showActions: Boolean = false
    private var dragging: Boolean = false

    private var screenW = 1080
    private var screenH = 2200
    private var velX = 4
    private var velY = 2
    private var animTick = 0

    private val hideBubbleRunnable = Runnable {
        bubbleTv?.visibility = View.GONE
    }

    private val animRunnable = object : Runnable {
        override fun run() {
            if (!isRunning) return
            animTick++
            robotView?.advance(animTick, roaming && !dragging && !showActions)

            val p = params
            val v = rootView
            if (roaming && !dragging && !showActions && p != null && v != null) {
                val maxW = (screenW - 220).coerceAtLeast(100)
                val maxH = (screenH - 360).coerceAtLeast(200)
                p.x += velX
                p.y += velY
                if (p.x <= 16) {
                    p.x = 16
                    velX = abs(velX)
                } else if (p.x >= maxW) {
                    p.x = maxW
                    velX = -abs(velX)
                }
                if (p.y <= 140) {
                    p.y = 140
                    velY = abs(velY)
                } else if (p.y >= maxH) {
                    p.y = maxH
                    velY = -abs(velY)
                }
                try {
                    windowManager.updateViewLayout(v, p)
                } catch (_: Exception) {
                }
            }
            handler.postDelayed(this, 60L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        updateScreenSize()
        createNotificationChannel()
    }

    private fun updateScreenSize() {
        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        windowManager.defaultDisplay.getRealMetrics(metrics)
        screenW = metrics.widthPixels
        screenH = metrics.heightPixels
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                isRunning = false
                removeOverlay()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_SAY -> {
                val msg = intent.getStringExtra("text") ?: ""
                if (isRunning && msg.isNotBlank()) {
                    showBubble(msg)
                }
            }
            ACTION_UPDATE -> {
                readIntentConfig(intent)
                applyConfigToViews()
            }
            else -> {
                readIntentConfig(intent)
                startForegroundSafe()
                if (rootView == null) {
                    createOverlay()
                } else {
                    applyConfigToViews()
                }
                val greeting = intent?.getStringExtra("greeting")
                if (!greeting.isNullOrBlank()) {
                    showBubble(greeting)
                } else {
                    showBubble("أهلاً! أنا $botName، اضغط عليا لو عايزني في حاجة ✨")
                }
                isRunning = true
                handler.removeCallbacks(animRunnable)
                handler.post(animRunnable)
            }
        }
        return START_STICKY
    }

    private fun readIntentConfig(intent: Intent?) {
        if (intent == null) return
        shape = intent.getStringExtra("shape") ?: shape
        botName = intent.getStringExtra("name") ?: botName
        bodyColor = intent.getIntExtra("color", bodyColor)
        bubbleBgColor = intent.getIntExtra("bubbleBgColor", bubbleBgColor)
        roaming = intent.getBooleanExtra("roaming", roaming)
    }

    private fun applyConfigToViews() {
        robotView?.updateStyle(shape, bodyColor)
        bubbleTv?.background = GradientDrawable().apply {
            setColor(bubbleBgColor)
            cornerRadius = 32f
            setStroke(2, bodyColor)
        }
    }

    private fun showBubble(text: String) {
        bubbleTv?.text = text
        bubbleTv?.visibility = View.VISIBLE
        handler.removeCallbacks(hideBubbleRunnable)
        handler.postDelayed(hideBubbleRunnable, 5500L)
    }

    private fun createOverlay() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            stopSelf()
            return
        }

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }

        val bubble = TextView(this).apply {
            text = ""
            setTextColor(Color.WHITE)
            textSize = 12f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(26, 14, 26, 14)
            maxWidth = 520
            gravity = Gravity.CENTER
            visibility = View.GONE
            background = GradientDrawable().apply {
                setColor(bubbleBgColor)
                cornerRadius = 32f
                setStroke(2, bodyColor)
            }
        }
        bubbleTv = bubble

        val actions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            visibility = View.GONE
            setPadding(10, 6, 10, 6)
            background = GradientDrawable().apply {
                setColor(Color.argb(215, 16, 16, 26))
                cornerRadius = 30f
                setStroke(1, Color.argb(110, 255, 255, 255))
            }
        }

        fun makeBtn(label: String, onClick: () -> Unit): TextView {
            return TextView(this).apply {
                text = label
                textSize = 15f
                setTextColor(Color.WHITE)
                setPadding(18, 10, 18, 10)
                setOnClickListener { onClick() }
            }
        }

        actions.addView(makeBtn("🎤") {
            val open = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra("openBotVoice", true)
            }
            startActivity(open)
            showActions = false
            actions.visibility = View.GONE
        })
        actions.addView(makeBtn("♪") {
            val svc = Intent(this, MusicLyricsService::class.java).apply {
                action = MusicLyricsService.ACTION_TOGGLE
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(svc)
                else startService(svc)
            } catch (_: Exception) {
            }
            showBubble(if (MusicLyricsService.isPlaying) "تمام، وقّفت الأغنية مؤقتاً" else "شغّلتلك الأغنية ♪")
        })
        actions.addView(makeBtn("🏠") {
            val open = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra("openBotTab", true)
            }
            startActivity(open)
            showActions = false
            actions.visibility = View.GONE
        })
        actions.addView(makeBtn("✕") {
            isRunning = false
            removeOverlay()
            stopSelf()
        })
        actionsRow = actions

        val pet = PetCanvasView(this, shape, bodyColor)
        val petSize = 190
        val petLp = LinearLayout.LayoutParams(petSize, petSize).apply {
            topMargin = 8
        }
        robotView = pet

        container.addView(bubble)
        container.addView(actions, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply { topMargin = 6 })
        container.addView(pet, petLp)

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (screenW - 260).coerceAtLeast(40)
            y = (screenH / 2)
        }
        params = lp

        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false

        pet.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    dragging = true
                    moved = false
                    startX = lp.x
                    startY = lp.y
                    touchX = event.rawX
                    touchY = event.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - touchX).toInt()
                    val dy = (event.rawY - touchY).toInt()
                    if (abs(dx) > 10 || abs(dy) > 10) moved = true
                    lp.x = (startX + dx).coerceIn(0, (screenW - 140).coerceAtLeast(100))
                    lp.y = (startY + dy).coerceIn(80, (screenH - 220).coerceAtLeast(200))
                    try {
                        windowManager.updateViewLayout(container, lp)
                    } catch (_: Exception) {
                    }
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    dragging = false
                    if (!moved) {
                        showActions = !showActions
                        actions.visibility = if (showActions) View.VISIBLE else View.GONE
                        if (showActions) {
                            val replies = listOf(
                                "أؤمرني يا بطل! أنا سامعك ✨",
                                "أنا $botName، نلعب ولا نشغّل أغنية؟ ♪",
                                "موجود دايماً معاك على الشاشة 💙",
                                "اضغط 🎤 وكلمني بصوتك!"
                            )
                            showBubble(replies[(animTick / 3) % replies.size])
                        }
                    }
                    true
                }
                else -> false
            }
        }

        try {
            windowManager.addView(container, lp)
            rootView = container
        } catch (_: Exception) {
            rootView = null
            isRunning = false
        }
    }

    private fun removeOverlay() {
        handler.removeCallbacksAndMessages(null)
        val v = rootView ?: return
        rootView = null
        try {
            windowManager.removeView(v)
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        removeOverlay()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startForegroundSafe() {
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
        val notif = builder
            .setContentTitle("$botName • روبوت الشاشة")
            .setContentText("متفاعل معاك على الشاشة")
            .setSmallIcon(android.R.drawable.ic_menu_compass)
            .setContentIntent(pending)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                "روبوت الشاشة التفاعلي",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(ch)
        }
    }

    private class PetCanvasView(
        context: Context,
        private var shape: String,
        private var bodyColor: Int
    ) : View(context) {
        private var tick = 0
        private var walking = true
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 5f
        }

        fun updateStyle(newShape: String, newColor: Int) {
            shape = newShape
            bodyColor = newColor
            invalidate()
        }

        fun advance(newTick: Int, isWalking: Boolean) {
            tick = newTick
            walking = isWalking
            invalidate()
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val w = width.toFloat()
            val h = height.toFloat()
            val cx = w / 2f
            val cy = h / 2f
            val bob = (sin(tick * 0.25) * 6f).toFloat()
            val legSwing = if (walking) (sin(tick * 0.45) * 10f).toFloat() else 0f
            val blink = (tick % 45) in 42..44

            // Soft shadow
            paint.color = Color.argb(60, 0, 0, 0)
            canvas.drawOval(RectF(cx - 42f, h - 22f, cx + 42f, h - 8f), paint)

            canvas.save()
            canvas.translate(0f, bob)

            when (shape) {
                "anime_chibi" -> drawAnimeChibi(canvas, cx, cy, blink, legSwing)
                "mecha" -> drawMecha(canvas, cx, cy, blink, legSwing)
                "cat_bot" -> drawCatBot(canvas, cx, cy, blink, legSwing)
                "ghost" -> drawGhost(canvas, cx, cy, blink)
                "orb" -> drawOrb(canvas, cx, cy, blink)
                else -> drawRobot(canvas, cx, cy, blink, legSwing)
            }

            canvas.restore()
        }

        private fun drawEyes(canvas: Canvas, cx: Float, y: Float, gap: Float, r: Float, color: Int, blink: Boolean) {
            paint.color = color
            if (blink) {
                strokePaint.color = color
                strokePaint.strokeWidth = 5f
                canvas.drawLine(cx - gap - r, y, cx - gap + r, y, strokePaint)
                canvas.drawLine(cx + gap - r, y, cx + gap + r, y, strokePaint)
            } else {
                canvas.drawCircle(cx - gap, y, r, paint)
                canvas.drawCircle(cx + gap, y, r, paint)
                paint.color = Color.WHITE
                canvas.drawCircle(cx - gap - r * 0.25f, y - r * 0.25f, r * 0.35f, paint)
                canvas.drawCircle(cx + gap - r * 0.25f, y - r * 0.25f, r * 0.35f, paint)
            }
        }

        private fun drawRobot(canvas: Canvas, cx: Float, cy: Float, blink: Boolean, leg: Float) {
            // Antenna
            strokePaint.color = bodyColor
            strokePaint.strokeWidth = 6f
            canvas.drawLine(cx, cy - 58f, cx, cy - 78f, strokePaint)
            paint.color = Color.parseColor("#00E5FF")
            canvas.drawCircle(cx, cy - 82f, 9f, paint)

            // Legs
            paint.color = Color.parseColor("#2A2A3E")
            canvas.drawRoundRect(RectF(cx - 26f, cy + 38f + leg * 0.5f, cx - 8f, cy + 68f + leg * 0.5f), 8f, 8f, paint)
            canvas.drawRoundRect(RectF(cx + 8f, cy + 38f - leg * 0.5f, cx + 26f, cy + 68f - leg * 0.5f), 8f, 8f, paint)

            // Arms
            canvas.drawRoundRect(RectF(cx - 60f, cy - 8f - leg * 0.4f, cx - 42f, cy + 30f - leg * 0.4f), 8f, 8f, paint)
            canvas.drawRoundRect(RectF(cx + 42f, cy - 8f + leg * 0.4f, cx + 60f, cy + 30f + leg * 0.4f), 8f, 8f, paint)

            // Body
            paint.color = bodyColor
            canvas.drawRoundRect(RectF(cx - 42f, cy - 12f, cx + 42f, cy + 44f), 18f, 18f, paint)
            paint.color = Color.argb(180, 255, 255, 255)
            canvas.drawCircle(cx, cy + 16f, 11f, paint)
            paint.color = Color.parseColor("#00E5FF")
            canvas.drawCircle(cx, cy + 16f, 6f, paint)

            // Head
            paint.color = bodyColor
            canvas.drawRoundRect(RectF(cx - 44f, cy - 62f, cx + 44f, cy - 8f), 22f, 22f, paint)
            // Visor
            paint.color = Color.parseColor("#0B1020")
            canvas.drawRoundRect(RectF(cx - 34f, cy - 50f, cx + 34f, cy - 18f), 14f, 14f, paint)
            drawEyes(canvas, cx, cy - 34f, 15f, 7f, Color.parseColor("#00E5FF"), blink)
        }

        private fun drawAnimeChibi(canvas: Canvas, cx: Float, cy: Float, blink: Boolean, leg: Float) {
            // Feet
            paint.color = Color.parseColor("#2A2A3E")
            canvas.drawCircle(cx - 16f, cy + 60f + leg * 0.4f, 10f, paint)
            canvas.drawCircle(cx + 16f, cy + 60f - leg * 0.4f, 10f, paint)

            // Cute dress/body
            paint.color = bodyColor
            val dress = Path().apply {
                moveTo(cx - 24f, cy + 10f)
                lineTo(cx + 24f, cy + 10f)
                lineTo(cx + 38f, cy + 54f)
                lineTo(cx - 38f, cy + 54f)
                close()
            }
            canvas.drawPath(dress, paint)

            // Hair back
            paint.color = bodyColor
            canvas.drawCircle(cx, cy - 22f, 52f, paint)
            // Face
            paint.color = Color.parseColor("#FFE4D6")
            canvas.drawCircle(cx, cy - 16f, 38f, paint)
            // Bangs
            paint.color = bodyColor
            canvas.drawArc(RectF(cx - 44f, cy - 62f, cx + 44f, cy + 14f), 180f, 180f, true, paint)
            // Cheek blush
            paint.color = Color.argb(110, 255, 105, 180)
            canvas.drawCircle(cx - 22f, cy - 6f, 7f, paint)
            canvas.drawCircle(cx + 22f, cy - 6f, 7f, paint)
            // Big sparkly eyes
            drawEyes(canvas, cx, cy - 18f, 16f, 9f, Color.parseColor("#231942"), blink)
        }

        private fun drawMecha(canvas: Canvas, cx: Float, cy: Float, blink: Boolean, leg: Float) {
            paint.color = Color.parseColor("#1F2937")
            canvas.drawRoundRect(RectF(cx - 34f, cy + 32f + leg * 0.4f, cx - 10f, cy + 68f + leg * 0.4f), 6f, 6f, paint)
            canvas.drawRoundRect(RectF(cx + 10f, cy + 32f - leg * 0.4f, cx + 34f, cy + 68f - leg * 0.4f), 6f, 6f, paint)
            // Shoulder armor
            paint.color = bodyColor
            canvas.drawRoundRect(RectF(cx - 64f, cy - 26f, cx + 64f, cy + 38f), 14f, 14f, paint)
            // Helmet
            paint.color = Color.parseColor("#111827")
            canvas.drawRoundRect(RectF(cx - 36f, cy - 64f, cx + 36f, cy - 18f), 12f, 12f, paint)
            // Glowing visor bar
            paint.color = if (blink) bodyColor else Color.parseColor("#FACC15")
            canvas.drawRoundRect(RectF(cx - 28f, cy - 46f, cx + 28f, cy - 34f), 6f, 6f, paint)
            // Core light
            paint.color = Color.parseColor("#38BDF8")
            canvas.drawCircle(cx, cy + 8f, 12f, paint)
        }

        private fun drawCatBot(canvas: Canvas, cx: Float, cy: Float, blink: Boolean, leg: Float) {
            // Ears
            paint.color = bodyColor
            val leftEar = Path().apply {
                moveTo(cx - 42f, cy - 26f)
                lineTo(cx - 36f, cy - 72f)
                lineTo(cx - 10f, cy - 42f)
                close()
            }
            val rightEar = Path().apply {
                moveTo(cx + 42f, cy - 26f)
                lineTo(cx + 36f, cy - 72f)
                lineTo(cx + 10f, cy - 42f)
                close()
            }
            canvas.drawPath(leftEar, paint)
            canvas.drawPath(rightEar, paint)

            // Body
            canvas.drawRoundRect(RectF(cx - 40f, cy - 6f, cx + 40f, cy + 52f + leg * 0.2f), 28f, 28f, paint)
            // Head
            canvas.drawCircle(cx, cy - 22f, 42f, paint)
            // Screen face
            paint.color = Color.parseColor("#0F172A")
            canvas.drawRoundRect(RectF(cx - 30f, cy - 36f, cx + 30f, cy - 6f), 14f, 14f, paint)
            drawEyes(canvas, cx, cy - 21f, 13f, 6f, Color.parseColor("#34D399"), blink)
        }

        private fun drawGhost(canvas: Canvas, cx: Float, cy: Float, blink: Boolean) {
            paint.color = bodyColor
            val p = Path().apply {
                arcTo(RectF(cx - 46f, cy - 58f, cx + 46f, cy + 28f), 180f, 180f)
                lineTo(cx + 46f, cy + 48f)
                lineTo(cx + 24f, cy + 34f)
                lineTo(cx, cy + 50f)
                lineTo(cx - 24f, cy + 34f)
                lineTo(cx - 46f, cy + 48f)
                close()
            }
            canvas.drawPath(p, paint)
            drawEyes(canvas, cx, cy - 16f, 16f, 8f, Color.WHITE, blink)
        }

        private fun drawOrb(canvas: Canvas, cx: Float, cy: Float, blink: Boolean) {
            paint.color = Color.argb(90, Color.red(bodyColor), Color.green(bodyColor), Color.blue(bodyColor))
            canvas.drawCircle(cx, cy, 58f, paint)
            paint.color = bodyColor
            canvas.drawCircle(cx, cy, 44f, paint)
            paint.color = Color.parseColor("#090B14")
            canvas.drawCircle(cx, cy, 30f, paint)
            drawEyes(canvas, cx, cy, 11f, 6f, Color.parseColor("#00E5FF"), blink)
        }
    }
}
