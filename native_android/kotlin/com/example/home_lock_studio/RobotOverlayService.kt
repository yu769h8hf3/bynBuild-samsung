package com.example.home_lock_studio

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ClipData
import android.content.ComponentName
import android.service.quicksettings.TileService
import android.content.ClipboardManager
import android.graphics.Bitmap
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Movie
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.graphics.drawable.Drawable
import android.text.Editable
import android.text.TextUtils
import android.text.TextWatcher
import android.widget.EditText
import android.widget.ImageView
import android.widget.ScrollView
import android.widget.TextView
import java.util.Locale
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
    private var circleOverlayView: View? = null
    private var appPickerOverlayView: View? = null
    private var liveScreenFrameView: View? = null
    private var liveScreenBarView: View? = null
    @Volatile private var cachedApps: List<OverlayAppEntry> = emptyList()

    private data class OverlayAppEntry(
        val label: String,
        val packageName: String,
        val className: String,
        val icon: Drawable?
    )

    private var speechRecognizer: SpeechRecognizer? = null
    private var directTts: TextToSpeech? = null
    private var directTtsReady = false
    private var isListening = false
    private var lastActionTimeMs = 0L

    private var shape: String = "anime_couple"
    private var bodyColor: Int = Color.parseColor("#00F0FF")
    private var bubbleBgColor: Int = Color.parseColor("#E6101324")
    private var botName: String = "روبو"
    private var roaming: Boolean = true
    private var showActions: Boolean = false
    private var dragging: Boolean = false

    private var screenW = 1080
    private var screenH = 2200
    private var velX = 5
    private var velY = 3
    private var animTick = 0

    private val hideBubbleRunnable = Runnable {
        bubbleTv?.visibility = View.GONE
    }

    private val animRunnable = object : Runnable {
        override fun run() {
            if (!isRunning) return
            animTick++

            val p = params
            val v = rootView
            if (roaming && !dragging && !showActions && circleOverlayView == null && p != null && v != null && v.isAttachedToWindow) {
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
            robotView?.advance(animTick, roaming && !dragging && !showActions)
            // 180ms keeps roaming smooth while preventing main-thread UI stalls / ANR
            handler.postDelayed(this, 180L)
        }
    }

    private fun canFireAction(): Boolean {
        val now = SystemClock.uptimeMillis()
        if (now - lastActionTimeMs < 350L) return false
        lastActionTimeMs = now
        return true
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        updateScreenSize()
        createNotificationChannel()
        // Initialize TTS asynchronously off startup critical path to avoid ANR
        handler.postDelayed({
            if (!isRunning && directTts == null) return@postDelayed
            try {
                directTts = TextToSpeech(applicationContext) { status ->
                    if (status == TextToSpeech.SUCCESS) {
                        try {
                            val res = directTts?.setLanguage(Locale("ar", "EG"))
                            directTtsReady = res != TextToSpeech.LANG_MISSING_DATA &&
                                res != TextToSpeech.LANG_NOT_SUPPORTED
                            if (!directTtsReady) {
                                directTts?.setLanguage(Locale("ar"))
                                directTtsReady = true
                            }
                        } catch (_: Exception) { }
                    }
                }
            } catch (_: Exception) { }
        }, 600L)
    }

    private fun updateScreenSize() {
        try {
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.getRealMetrics(metrics)
            screenW = metrics.widthPixels.coerceAtLeast(320)
            screenH = metrics.heightPixels.coerceAtLeast(480)
        } catch (_: Exception) { }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                isRunning = false
                syncQuickTileState()
                removeLiveScreenOverlay()
                removeAppPickerOverlay()
                removeCircleOverlay()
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
                startForegroundSafe(withMicrophone = false)
                if (rootView == null) {
                    createOverlay()
                } else {
                    applyConfigToViews()
                }
                val greeting = intent?.getStringExtra("greeting")
                if (!greeting.isNullOrBlank()) {
                    showBubble(greeting)
                } else {
                    showBubble("أهلاً! أنا $botName، اضغط عليا لو عايزني ✨")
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
        syncQuickTileState()
    }

    private fun syncQuickTileState() {
        try {
            getSharedPreferences(AssistantQuickTileService.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(AssistantQuickTileService.KEY_SHAPE, shape)
                .putString(AssistantQuickTileService.KEY_NAME, botName)
                .apply()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                TileService.requestListeningState(
                    this,
                    ComponentName(this, AssistantQuickTileService::class.java)
                )
            }
        } catch (_: Exception) { }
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
        handler.post {
            try {
                bubbleTv?.text = text
                bubbleTv?.visibility = View.VISIBLE
                handler.removeCallbacks(hideBubbleRunnable)
                handler.postDelayed(hideBubbleRunnable, 4800L)
            } catch (_: Exception) { }
        }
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

        // Streamlined modern neon actions row (Tasks & Music REMOVED as requested!)
        val actions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            visibility = View.GONE
            setPadding(12, 8, 12, 8)
            background = GradientDrawable().apply {
                setColor(Color.argb(232, 13, 15, 30))
                cornerRadius = 30f
                setStroke(2, Color.argb(140, 0, 240, 255))
            }
        }

        fun makeBtn(label: String, onClick: () -> Unit): TextView {
            return TextView(this).apply {
                text = label
                textSize = 12.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                setTextColor(Color.WHITE)
                setPadding(16, 10, 16, 10)
                setOnClickListener {
                    if (canFireAction()) onClick()
                }
            }
        }

        actions.addView(makeBtn("🎤 كلام") {
            startDirectListening()
        })
        actions.addView(makeBtn("🖥 لايف") {
            actions.visibility = View.GONE
            showActions = false
            showLiveScreenOverlay()
        })
        actions.addView(makeBtn("⭕ حدد") {
            actions.visibility = View.GONE
            showActions = false
            showCircleToSelectOverlay()
        })
        actions.addView(makeBtn("📱 تطبيقات") {
            actions.visibility = View.GONE
            showActions = false
            showAppPickerOverlay()
        })
        actions.addView(makeBtn("✕") {
            isRunning = false
            removeAppPickerOverlay()
            removeCircleOverlay()
            removeOverlay()
            stopSelf()
        })
        actionsRow = actions

        val pet = PetCanvasView(this, shape, bodyColor)
        val petSize = 186
        val petLp = LinearLayout.LayoutParams(petSize, petSize).apply {
            topMargin = 8
        }
        robotView = pet

        container.addView(bubble)
        container.addView(
            actions,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = 6 }
        )
        container.addView(pet, petLp)

        val directMic = TextView(this).apply {
            text = "🎤 تحدث معي"
            textSize = 11.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setPadding(18, 8, 18, 8)
            background = GradientDrawable().apply {
                setColor(Color.argb(230, 16, 18, 36))
                cornerRadius = 28f
                setStroke(2, bodyColor)
            }
            setOnClickListener {
                if (canFireAction()) startDirectListening()
            }
        }
        container.addView(
            directMic,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = 4 }
        )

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
                        if (container.isAttachedToWindow) {
                            windowManager.updateViewLayout(container, lp)
                        }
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
                                "أنا $botName، تحب نحدد حاجة أو نفتح تطبيق؟",
                                "موجود معاك على الشاشة 💙"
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

    /**
     * Circle-to-Select transparent neon overlay (inspired by Samsung/Google Circle to Search).
     * Lets user draw a glowing cyan-purple-pink loop directly over any part of the screen,
     * then presents a sleek floating action pill (Translate / Ask Bot / Copy / Close).
     */
    private fun showCircleToSelectOverlay() {
        if (circleOverlayView != null) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) return

        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val overlayRoot = FrameLayout(this).apply {
            setBackgroundColor(Color.argb(128, 6, 7, 15))
        }

        val hintPill = TextView(this).apply {
            text = "لف بدائرة بصبعك حول أي نص على الشاشة ✨"
            setTextColor(Color.WHITE)
            textSize = 13f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(18), dp(10), dp(18), dp(10))
            background = GradientDrawable().apply {
                setColor(Color.argb(232, 14, 17, 32))
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.parseColor("#9D4EDD"))
            }
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.CENTER_HORIZONTAL
            ).apply {
                topMargin = dp(52)
            }
        }

        // Sleek frosted-glass OCR • Offline result card matching 1000108097.jpg
        val cardOuter = FrameLayout(this).apply {
            visibility = View.GONE
            setPadding(dp(2), dp(2), dp(2), dp(2))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    Color.parseColor("#00F0FF"),
                    Color.parseColor("#9D4EDD"),
                    Color.parseColor("#FF2E93")
                )
            ).apply { cornerRadius = dp(22).toFloat() }
        }
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            background = GradientDrawable().apply {
                setColor(Color.argb(242, 14, 17, 32))
                cornerRadius = dp(20).toFloat()
            }
        }

        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val badge = TextView(this).apply {
            text = "⚡ OCR • Offline"
            setTextColor(Color.parseColor("#6EE7B7"))
            textSize = 11.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(12), dp(5), dp(12), dp(5))
            background = GradientDrawable().apply {
                setColor(Color.argb(42, 16, 185, 129))
                cornerRadius = dp(18).toFloat()
                setStroke(1, Color.parseColor("#10B981"))
            }
        }
        val closeCard = TextView(this).apply {
            text = "✕"
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 17f
            setPadding(dp(12), dp(2), dp(4), dp(2))
            setOnClickListener { removeCircleOverlay() }
        }
        topRow.addView(badge)
        topRow.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(0, 1, 1f) })
        topRow.addView(closeCard)
        card.addView(topRow)

        val srcLabel = TextView(this).apply {
            text = "ENGLISH / النص المحدد"
            setTextColor(Color.parseColor("#94A3B8"))
            textSize = 10.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(0, dp(12), 0, dp(4))
        }
        card.addView(srcLabel)

        val srcText = TextView(this).apply {
            text = "لف الدائرة حول أي نص على الشاشة لقراءته وترجمته فوراً ✨"
            setTextColor(Color.WHITE)
            textSize = 13.5f
            setLineSpacing(4f, 1.15f)
        }
        card.addView(srcText)

        card.addView(View(this).apply {
            setBackgroundColor(Color.argb(55, 255, 255, 255))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                1
            ).apply {
                topMargin = dp(12)
                bottomMargin = dp(10)
            }
        })

        val arLabel = TextView(this).apply {
            text = "ARABIC"
            setTextColor(Color.parseColor("#94A3B8"))
            textSize = 10.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(0, 0, 0, dp(4))
        }
        card.addView(arLabel)

        val arText = TextView(this).apply {
            text = "الترجمة العربية أوفلاين هتظهر هنا فوراً"
            setTextColor(Color.parseColor("#E2E8F0"))
            textSize = 14.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setLineSpacing(4f, 1.2f)
        }
        card.addView(arText)

        val actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(14) }
        }
        fun chipBtn(label: String, strokeHex: String, onClick: () -> Unit): TextView {
            val col = Color.parseColor(strokeHex)
            return TextView(this).apply {
                text = label
                setTextColor(Color.WHITE)
                textSize = 12f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                gravity = Gravity.CENTER
                setPadding(dp(12), dp(8), dp(12), dp(8))
                background = GradientDrawable().apply {
                    setColor(Color.argb(45, Color.red(col), Color.green(col), Color.blue(col)))
                    cornerRadius = dp(14).toFloat()
                    setStroke(1, col)
                }
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginEnd = dp(6)
                }
                setOnClickListener { onClick() }
            }
        }
        actionsRow.addView(chipBtn("Copy", "#00F0FF") {
            try {
                val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                val out = arText.text?.toString().orEmpty()
                cm.setPrimaryClip(ClipData.newPlainText("StyleHomeOCR", out))
            } catch (_: Exception) { }
            showBubble("تم نسخ الترجمة ✅")
        })
        actionsRow.addView(chipBtn("Speak", "#9D4EDD") {
            val selected = srcText.text?.toString()?.trim().orEmpty()
            val translated = arText.text?.toString()?.trim().orEmpty()
            val toSpeak = when {
                translated.isNotEmpty() &&
                    !translated.startsWith("الترجمة العربية") &&
                    !translated.startsWith("جاري الترجمة") &&
                    !translated.startsWith("فعّل خدمة") &&
                    !translated.startsWith("لم يتم العثور") -> translated
                selected.isNotEmpty() && !selected.startsWith("لف الدائرة") -> selected
                else -> ""
            }
            if (toSpeak.isNotEmpty()) {
                speakDirect(toSpeak)
            } else {
                showBubble("حدد نصاً على الشاشة أولاً لقراءته.")
            }
        })
        actionsRow.addView(chipBtn("Ask Bot", "#FF2E93") {
            removeCircleOverlay()
            openOverlayAction("openBotTab")
        })
        card.addView(actionsRow)
        cardOuter.addView(card)

        val canvasView = CircleSelectCanvasView(this) { bounds ->
            hintPill.visibility = View.GONE
            val cardW = (screenW * 0.84f).toInt().coerceIn(dp(260), dp(380))
            val lp = FrameLayout.LayoutParams(
                cardW,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.CENTER_HORIZONTAL
            ).apply {
                topMargin = (bounds.bottom.toInt() + dp(18)).coerceIn(dp(100), (screenH - dp(290)).coerceAtLeast(dp(120)))
            }
            cardOuter.layoutParams = lp
            cardOuter.visibility = View.VISIBLE

            // Read real screen text inside drawn circle bounds (Accessibility -> Screenshot OCR fallback)
            // Never reads stale clipboard text.
            fun handleExtractedText(raw: String) {
                val clean = raw.trim()
                if (clean.isEmpty()) {
                    srcText.text = "لم يتم العثور على نص داخل الدائرة"
                    arText.text = "جرّب تحديد منطقة أوضح تحتوي على نص ظاهر على الشاشة."
                    return
                }
                val snippet = clean.take(400)
                srcText.text = snippet
                arText.text = "جاري الترجمة محلياً بدون نت..."
                OfflineTranslator.translateLines(
                    lines = listOf(snippet),
                    sourceCode = "en",
                    targetCode = "ar",
                    onSuccess = { res ->
                        handler.post {
                            arText.text = res.firstOrNull()?.takeIf { it.isNotBlank() } ?: snippet
                        }
                    },
                    onError = { _ ->
                        handler.post {
                            arText.text = snippet
                        }
                    }
                )
            }

            if (!ScreenReaderAccessibilityService.isEnabled()) {
                srcText.text = "يلزم تفعيل خدمة قراءة الشاشة"
                arText.text = "فعّل خدمة (قارئ الشاشة ستايل هوم) من إعدادات إمكانية الوصول لقراءة النص المحدد مباشرة."
                try {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                } catch (_: Exception) { }
            } else {
                val nodeText = ScreenReaderAccessibilityService.extractTextInBounds(
                    bounds = bounds,
                    excludePackage = packageName
                )
                if (nodeText.isNotEmpty()) {
                    handleExtractedText(nodeText)
                } else {
                    srcText.text = "جاري قراءة النص المحدد من الشاشة..."
                    arText.text = "..."
                    val prevVis = overlayRoot.visibility
                    overlayRoot.visibility = View.INVISIBLE
                    handler.postDelayed({
                        ScreenReaderAccessibilityService.captureScreenBitmap(
                            onSuccess = { fullBmp ->
                                val x = bounds.left.toInt().coerceIn(0, (fullBmp.width - 1).coerceAtLeast(0))
                                val y = bounds.top.toInt().coerceIn(0, (fullBmp.height - 1).coerceAtLeast(0))
                                val w = bounds.width().toInt().coerceIn(1, (fullBmp.width - x).coerceAtLeast(1))
                                val h = bounds.height().toInt().coerceIn(1, (fullBmp.height - y).coerceAtLeast(1))
                                val cropped = try {
                                    Bitmap.createBitmap(fullBmp, x, y, w, h)
                                } catch (_: Exception) {
                                    fullBmp
                                }
                                OfflineOcr.recognizeText(
                                    bitmap = cropped,
                                    onSuccess = { ocrText ->
                                        handler.post {
                                            overlayRoot.visibility = prevVis
                                            handleExtractedText(ocrText)
                                        }
                                        if (cropped !== fullBmp) cropped.recycle()
                                        fullBmp.recycle()
                                    },
                                    onError = { _ ->
                                        handler.post {
                                            overlayRoot.visibility = prevVis
                                            handleExtractedText("")
                                        }
                                        if (cropped !== fullBmp) cropped.recycle()
                                        fullBmp.recycle()
                                    }
                                )
                            },
                            onError = { _ ->
                                handler.post {
                                    overlayRoot.visibility = prevVis
                                    handleExtractedText("")
                                }
                            }
                        )
                    }, 120L)
                }
            }
        }

        overlayRoot.addView(
            canvasView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        overlayRoot.addView(hintPill)
        overlayRoot.addView(cardOuter)

        val closeBottom = TextView(this).apply {
            text = "إغلاق ✕"
            setTextColor(Color.WHITE)
            textSize = 12f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(dp(20), dp(9), dp(20), dp(9))
            background = GradientDrawable().apply {
                setColor(Color.argb(220, 255, 46, 147))
                cornerRadius = dp(24).toFloat()
            }
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            ).apply { bottomMargin = dp(28) }
            setOnClickListener { removeCircleOverlay() }
        }
        overlayRoot.addView(closeBottom)

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )

        try {
            windowManager.addView(overlayRoot, lp)
            circleOverlayView = overlayRoot
        } catch (_: Exception) {
            circleOverlayView = null
            showBubble("تعذّر فتح أداة التحديد بالدائرة.")
        }
    }

    private fun removeCircleOverlay() {
        val v = circleOverlayView ?: return
        circleOverlayView = null
        try {
            windowManager.removeView(v)
        } catch (_: Exception) { }
    }

    /**
     * Floating dark frosted-glass neon 'Open App' popup panel directly over the home screen
     * next to the floating robot bubble (matches 1000108081.jpg).
     * Loads apps & icons strictly on a background thread to prevent ANR on Android 12.
     */
    private fun showAppPickerOverlay() {
        if (appPickerOverlayView != null) {
            removeAppPickerOverlay()
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) return

        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val backdrop = FrameLayout(this).apply {
            setBackgroundColor(Color.argb(120, 6, 7, 15))
            setOnClickListener { removeAppPickerOverlay() }
        }

        // Gradient cyan-to-purple border container
        val cardOuter = FrameLayout(this).apply {
            setPadding(dp(2), dp(2), dp(2), dp(2))
            isClickable = true
            isFocusable = true
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    Color.parseColor("#00F0FF"),
                    Color.parseColor("#7C4DFF"),
                    Color.parseColor("#9D4EDD")
                )
            ).apply { cornerRadius = dp(24).toFloat() }
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            background = GradientDrawable().apply {
                setColor(Color.argb(238, 13, 15, 30))
                cornerRadius = dp(22).toFloat()
            }
        }

        // Header: Open App + close X
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val titleTv = TextView(this).apply {
            text = "Open App"
            setTextColor(Color.WHITE)
            textSize = 18f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        val closeBtn = TextView(this).apply {
            text = "✕"
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 18f
            setPadding(dp(12), dp(4), dp(6), dp(4))
            setOnClickListener { removeAppPickerOverlay() }
        }
        header.addView(titleTv)
        header.addView(closeBtn)
        card.addView(header)

        // Sleek dark rounded search bar
        val searchInput = EditText(this).apply {
            hint = "🔍  Search apps..."
            setHintTextColor(Color.parseColor("#94A3B8"))
            setTextColor(Color.WHITE)
            textSize = 13.5f
            isSingleLine = true
            setPadding(dp(14), dp(9), dp(14), dp(9))
            background = GradientDrawable().apply {
                setColor(Color.argb(225, 22, 26, 46))
                cornerRadius = dp(18).toFloat()
                setStroke(1, Color.argb(85, 255, 255, 255))
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(12)
                bottomMargin = dp(12)
            }
        }
        card.addView(searchInput)

        val statusTv = TextView(this).apply {
            text = "جاري تحميل التطبيقات..."
            setTextColor(Color.parseColor("#A5B4FC"))
            textSize = 12.5f
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(26), dp(8), dp(26))
        }
        card.addView(statusTv)

        val scroll = ScrollView(this).apply {
            visibility = View.GONE
            isVerticalScrollBarEnabled = false
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(290)
            )
        }
        val gridContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        scroll.addView(gridContainer)
        card.addView(scroll)
        cardOuter.addView(card)

        val cardWidth = (screenW * 0.78f).toInt().coerceIn(dp(260), dp(360))
        backdrop.addView(
            cardOuter,
            FrameLayout.LayoutParams(
                cardWidth,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
        )

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )

        try {
            windowManager.addView(backdrop, lp)
            appPickerOverlayView = backdrop
        } catch (_: Exception) {
            appPickerOverlayView = null
            openOverlayAction("openAppPicker")
            return
        }

        fun renderGrid(itemsAll: List<OverlayAppEntry>, filter: String) {
            gridContainer.removeAllViews()
            val q = filter.trim().lowercase(Locale.getDefault())
            val items = if (q.isEmpty()) itemsAll else itemsAll.filter {
                it.label.lowercase(Locale.getDefault()).contains(q)
            }
            if (items.isEmpty()) {
                gridContainer.addView(TextView(this).apply {
                    text = "مفيش تطبيق بالاسم ده"
                    setTextColor(Color.parseColor("#94A3B8"))
                    textSize = 12.5f
                    gravity = Gravity.CENTER
                    setPadding(dp(8), dp(24), dp(8), dp(24))
                })
                return
            }
            val cols = 4
            var rowLayout: LinearLayout? = null
            items.forEachIndexed { idx, entry ->
                if (idx % cols == 0) {
                    rowLayout = LinearLayout(this).apply {
                        orientation = LinearLayout.HORIZONTAL
                        weightSum = cols.toFloat()
                        layoutParams = LinearLayout.LayoutParams(
                            LinearLayout.LayoutParams.MATCH_PARENT,
                            LinearLayout.LayoutParams.WRAP_CONTENT
                        ).apply { bottomMargin = dp(12) }
                    }
                    gridContainer.addView(rowLayout)
                }
                val cell = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    gravity = Gravity.CENTER_HORIZONTAL
                    setPadding(dp(3), dp(4), dp(3), dp(4))
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                    setOnClickListener {
                        removeAppPickerOverlay()
                        try {
                            val launch = Intent(Intent.ACTION_MAIN)
                                .addCategory(Intent.CATEGORY_LAUNCHER)
                                .setClassName(entry.packageName, entry.className)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(launch)
                        } catch (_: Exception) {
                            showBubble("تعذّر فتح ${entry.label}")
                        }
                    }
                }
                val iconTile = FrameLayout(this).apply {
                    layoutParams = LinearLayout.LayoutParams(dp(50), dp(50))
                    setPadding(dp(7), dp(7), dp(7), dp(7))
                    background = GradientDrawable().apply {
                        setColor(Color.argb(220, 26, 30, 52))
                        cornerRadius = dp(14).toFloat()
                        setStroke(1, Color.argb(95, 124, 77, 255))
                    }
                }
                val iconView = ImageView(this).apply {
                    layoutParams = FrameLayout.LayoutParams(
                        FrameLayout.LayoutParams.MATCH_PARENT,
                        FrameLayout.LayoutParams.MATCH_PARENT
                    )
                    scaleType = ImageView.ScaleType.FIT_CENTER
                    if (entry.icon != null) setImageDrawable(entry.icon)
                }
                iconTile.addView(iconView)
                val labelTv = TextView(this).apply {
                    text = entry.label
                    setTextColor(Color.WHITE)
                    textSize = 10.5f
                    maxLines = 1
                    ellipsize = TextUtils.TruncateAt.END
                    gravity = Gravity.CENTER
                    setPadding(dp(2), dp(6), dp(2), 0)
                }
                cell.addView(iconTile)
                cell.addView(labelTv)
                rowLayout?.addView(cell)
            }
            val rem = items.size % cols
            if (rem != 0 && rowLayout != null) {
                for (k in 0 until (cols - rem)) {
                    rowLayout?.addView(View(this).apply {
                        layoutParams = LinearLayout.LayoutParams(0, 1, 1f)
                    })
                }
            }
        }

        fun bindApps(list: List<OverlayAppEntry>) {
            statusTv.visibility = View.GONE
            if (list.isEmpty()) {
                statusTv.text = "لم أجد تطبيقات قابلة للفتح"
                statusTv.visibility = View.VISIBLE
                return
            }
            scroll.visibility = View.VISIBLE
            renderGrid(list, searchInput.text?.toString() ?: "")
            searchInput.addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                    renderGrid(list, s?.toString() ?: "")
                }
                override fun afterTextChanged(s: Editable?) {}
            })
        }

        if (cachedApps.isNotEmpty()) {
            bindApps(cachedApps)
            return
        }

        Thread {
            val loaded = try {
                val pm = packageManager
                val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                val resolved = if (Build.VERSION.SDK_INT >= 33) {
                    pm.queryIntentActivities(launcher, PackageManager.ResolveInfoFlags.of(0))
                } else {
                    @Suppress("DEPRECATION")
                    pm.queryIntentActivities(launcher, 0)
                }
                resolved.filter { it.activityInfo.packageName != packageName }
                    .mapNotNull { ri ->
                        try {
                            OverlayAppEntry(
                                label = ri.loadLabel(pm).toString(),
                                packageName = ri.activityInfo.packageName,
                                className = ri.activityInfo.name,
                                icon = try { ri.loadIcon(pm) } catch (_: Exception) { null }
                            )
                        } catch (_: Exception) {
                            null
                        }
                    }
                    .sortedBy { it.label.lowercase(Locale.getDefault()) }
            } catch (_: Exception) {
                emptyList()
            }
            cachedApps = loaded
            handler.post {
                if (appPickerOverlayView == backdrop) {
                    bindApps(loaded)
                }
            }
        }.start()
    }

    private fun removeAppPickerOverlay() {
        val v = appPickerOverlayView ?: return
        appPickerOverlayView = null
        try {
            windowManager.removeView(v)
        } catch (_: Exception) { }
    }

    /**
     * Sleek Gemini-Live inspired 'Live Screen' neon aura border + floating bottom control bar
     * (matches 1000108098.jpg): Circle / Read Text (Speak + Offline Translate) / Ask Bot / Stop.
     */
    private fun showLiveScreenOverlay() {
        if (liveScreenFrameView != null || liveScreenBarView != null) {
            removeLiveScreenOverlay()
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) return

        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        // 1. Non-touchable glowing cyan->purple->pink screen aura frame + top 'Screen sharing active' pill
        val frameRoot = FrameLayout(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.TRANSPARENT, Color.TRANSPARENT)
            ).apply {
                setStroke(dp(3), Color.parseColor("#9D4EDD"))
            }
        }
        val topPill = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(16), dp(8), dp(16), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.argb(232, 14, 17, 32))
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.parseColor("#9D4EDD"))
            }
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.CENTER_HORIZONTAL
            ).apply { topMargin = dp(42) }
        }
        val liveDot = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(dp(9), dp(9)).apply { marginEnd = dp(8) }
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#00F0FF"))
            }
        }
        val liveLabel = TextView(this).apply {
            text = "Screen sharing active"
            setTextColor(Color.WHITE)
            textSize = 12.5f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        topPill.addView(liveDot)
        topPill.addView(liveLabel)
        frameRoot.addView(topPill)

        val frameLp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )

        // 2. Interactive floating frosted-glass bottom control bar
        val barRoot = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(8), dp(10), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.argb(240, 17, 19, 37))
                cornerRadius = dp(30).toFloat()
                setStroke(dp(1), Color.argb(140, 0, 240, 255))
            }
        }

        val liveBadge = TextView(this).apply {
            text = "Live\nScreen"
            setTextColor(Color.parseColor("#67E8F9"))
            textSize = 10f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(dp(4), 0, dp(8), 0)
        }
        barRoot.addView(liveBadge)

        fun barChip(label: String, onClick: () -> Unit): TextView {
            return TextView(this).apply {
                text = label
                setTextColor(Color.WHITE)
                textSize = 11.5f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                setPadding(dp(11), dp(8), dp(11), dp(8))
                background = GradientDrawable().apply {
                    setColor(Color.argb(70, 255, 255, 255))
                    cornerRadius = dp(18).toFloat()
                    setStroke(1, Color.argb(85, 255, 255, 255))
                }
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { marginEnd = dp(6) }
                setOnClickListener {
                    if (canFireAction()) onClick()
                }
            }
        }

        barRoot.addView(barChip("Circle") {
            showCircleToSelectOverlay()
        })
        barRoot.addView(barChip("Read Text") {
            if (!ScreenReaderAccessibilityService.isEnabled()) {
                showBubble("فعّل خدمة (قارئ الشاشة ستايل هوم) من إمكانية الوصول لقراءة الصفحة مباشرة ✨")
                try {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                } catch (_: Exception) { }
                return@barChip
            }

            fun readAndSpeak(raw: String) {
                val clean = raw.trim()
                if (clean.isEmpty()) {
                    showBubble("لم يتم العثور على نص ظاهر في هذه الصفحة.")
                    return
                }
                val snippet = clean.take(600)
                speakDirect(snippet.take(360))
                showBubble(snippet.take(220))
                OfflineTranslator.translateLines(
                    lines = listOf(snippet.take(280)),
                    sourceCode = "en",
                    targetCode = "ar",
                    onSuccess = { res ->
                        val translated = res.firstOrNull()?.takeIf { it.isNotBlank() } ?: snippet
                        showBubble(translated.take(220))
                    },
                    onError = { _ ->
                        showBubble(snippet.take(220))
                    }
                )
            }

            val pageText = ScreenReaderAccessibilityService.extractVisibleScreenText(
                excludePackage = packageName
            )
            if (pageText.isNotEmpty()) {
                readAndSpeak(pageText)
            } else {
                showBubble("جاري قراءة الصفحة من الشاشة...")
                ScreenReaderAccessibilityService.captureScreenBitmap(
                    onSuccess = { fullBmp ->
                        OfflineOcr.recognizeText(
                            bitmap = fullBmp,
                            onSuccess = { ocrText ->
                                handler.post { readAndSpeak(ocrText) }
                                fullBmp.recycle()
                            },
                            onError = { _ ->
                                handler.post { readAndSpeak("") }
                                fullBmp.recycle()
                            }
                        )
                    },
                    onError = { _ ->
                        handler.post { readAndSpeak("") }
                    }
                )
            }
        })
        barRoot.addView(barChip("Ask Bot") {
            removeLiveScreenOverlay()
            openOverlayAction("openBotTab")
        })

        val stopBtn = TextView(this).apply {
            text = "✕"
            setTextColor(Color.WHITE)
            textSize = 15f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(dp(34), dp(34))
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#FF2E93"))
            }
            setOnClickListener { removeLiveScreenOverlay() }
        }
        barRoot.addView(stopBtn)

        val barLp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dp(32)
        }

        try {
            windowManager.addView(frameRoot, frameLp)
            liveScreenFrameView = frameRoot
            windowManager.addView(barRoot, barLp)
            liveScreenBarView = barRoot
        } catch (_: Exception) {
            removeLiveScreenOverlay()
            showBubble("تعذّر تشغيل شريط Live Screen.")
        }
    }

    private fun removeLiveScreenOverlay() {
        liveScreenFrameView?.let { v ->
            liveScreenFrameView = null
            try { windowManager.removeView(v) } catch (_: Exception) { }
        }
        liveScreenBarView?.let { v ->
            liveScreenBarView = null
            try { windowManager.removeView(v) } catch (_: Exception) { }
        }
    }

    private fun openOverlayAction(actionName: String) {
        try {
            val open = Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra(actionName, true)
            }
            startActivity(open)
        } catch (_: Exception) {
            showBubble("مش قادر أفتح الأداة دلوقتي.")
        }
    }

    private fun startDirectListening() {
        if (isListening) {
            try { speechRecognizer?.stopListening() } catch (_: Exception) { }
            isListening = false
            return
        }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            showBubble("اسمح للميكروفون من داخل التطبيق أول مرة.")
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            showBubble("خدمة تحويل الصوت لنص غير متاحة.")
            return
        }
        try {
            // Safely try upgrading FGS type to include microphone; never crash on Android 14+ restrictions
            startForegroundSafe(withMicrophone = true)

            if (speechRecognizer == null) {
                speechRecognizer = SpeechRecognizer.createSpeechRecognizer(applicationContext).also { recognizer ->
                    recognizer.setRecognitionListener(object : RecognitionListener {
                        override fun onReadyForSpeech(params: android.os.Bundle?) {
                            isListening = true
                            showBubble("سامعك… اتكلم دلوقتي 🎤")
                        }
                        override fun onBeginningOfSpeech() { showBubble("مكمل معاك…") }
                        override fun onRmsChanged(rmsdB: Float) { }
                        override fun onBufferReceived(buffer: ByteArray?) { }
                        override fun onEndOfSpeech() {
                            isListening = false
                            showBubble("ثانية، بفهم كلامك…")
                        }
                        override fun onError(error: Int) {
                            isListening = false
                            val message = when (error) {
                                SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
                                    "ما سمعتش كلام واضح. جرّب تاني."
                                SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
                                    "إذن الميكروفون غير مفعّل."
                                else -> "حصلت مشكلة في الميكروفون. جرّب تاني."
                            }
                            showBubble(message)
                        }
                        override fun onResults(results: android.os.Bundle?) {
                            isListening = false
                            val spoken = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                                ?.firstOrNull()?.trim().orEmpty()
                            if (spoken.isBlank()) {
                                showBubble("ما وصلنيش كلام. جرّب تاني.")
                            } else {
                                handleDirectVoice(spoken)
                            }
                        }
                        override fun onPartialResults(partialResults: android.os.Bundle?) { }
                        override fun onEvent(eventType: Int, params: android.os.Bundle?) { }
                    })
                }
            }
            val speechIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-EG")
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "ar-EG")
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            isListening = true
            speechRecognizer?.startListening(speechIntent)
        } catch (_: SecurityException) {
            isListening = false
            showBubble("أندرويد منع الميكروفون في الخلفية. افتح التطبيق وجرب تاني.")
        } catch (_: Exception) {
            isListening = false
            showBubble("مش قادر أشغّل الميكروفون دلوقتي.")
        }
    }

    private fun handleDirectVoice(spoken: String) {
        val q = spoken.lowercase(Locale("ar", "EG"))
        val reply = when {
            q.contains("السلام عليكم") -> "وعليكم السلام ورحمة الله، عامل إيه؟"
            q.contains("اسمك") -> "أنا $botName، مساعدك على الشاشة."
            q.contains("عامل ايه") || q.contains("عامل إيه") || q.contains("اخبارك") || q.contains("أخبارك") ->
                "أنا تمام، وجاهز أساعدك!"
            q.contains("الساعة") || q.contains("الوقت") ->
                "الوقت دلوقتي " + java.text.SimpleDateFormat("h:mm a", Locale("ar", "EG")).format(java.util.Date())
            q.contains("اخفي") || q.contains("اختفي") || q.contains("اقفل الروبوت") -> {
                handler.postDelayed({
                    isRunning = false
                    removeCircleOverlay()
                    removeOverlay()
                    stopSelf()
                }, 1500L)
                "حاضر، هختفي دلوقتي."
            }
            q.contains("شكرا") || q.contains("شكرًا") -> "العفو، أنا موجود دايماً."
            else -> "سمعتك: $spoken ✨"
        }
        showBubble(reply)
        speakDirect(reply)
    }

    private fun speakDirect(text: String) {
        if (directTtsReady) {
            try { directTts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "overlay_reply") } catch (_: Exception) { }
        }
    }

    private fun buildRobotNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java)
        val pending = PendingIntent.getActivity(
            this, 0, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(this, CHANNEL_ID)
        else @Suppress("DEPRECATION") Notification.Builder(this)
        return builder.setContentTitle("$botName • روبوت الشاشة")
            .setContentText("متفاعل معاك على الشاشة")
            .setSmallIcon(android.R.drawable.ic_menu_compass)
            .setContentIntent(pending)
            .setOngoing(true)
            .build()
    }

    private fun removeOverlay() {
        handler.removeCallbacksAndMessages(null)
        val v = rootView ?: return
        rootView = null
        try {
            windowManager.removeView(v)
        } catch (_: Exception) { }
    }

    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        try { speechRecognizer?.destroy() } catch (_: Exception) { }
        speechRecognizer = null
        try { directTts?.stop(); directTts?.shutdown() } catch (_: Exception) { }
        directTts = null
        removeLiveScreenOverlay()
        removeAppPickerOverlay()
        removeCircleOverlay()
        removeOverlay()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startForegroundSafe(withMicrophone: Boolean) {
        val notif = buildRobotNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val type = if (withMicrophone &&
                    checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                ) {
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                } else {
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                }
                startForeground(NOTIF_ID, notif, type)
            } else {
                startForeground(NOTIF_ID, notif)
            }
        } catch (_: Exception) {
            // Fallback gracefully without microphone type so Android 14+ never crashes the service
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
                }
            } catch (_: Exception) { }
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "روبوت الشاشة التفاعلي",
                    NotificationManager.IMPORTANCE_LOW
                )
                getSystemService(NotificationManager::class.java)?.createNotificationChannel(ch)
            } catch (_: Exception) { }
        }
    }

    /** Transparent full-screen drawing canvas for Circle-to-Select neon loop. */
    private class CircleSelectCanvasView(
        context: Context,
        private val onSelected: (RectF) -> Unit
    ) : View(context) {
        private val path = Path()
        val lastBounds = RectF()
        private var hasSelection = false

        private val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 22f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
            alpha = 90
        }
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 9f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }

        private fun ensureShaders() {
            val w = width.toFloat().coerceAtLeast(1f)
            val h = height.toFloat().coerceAtLeast(1f)
            val grad = LinearGradient(
                0f, 0f, w, h,
                intArrayOf(
                    Color.parseColor("#00F0FF"),
                    Color.parseColor("#9D4EDD"),
                    Color.parseColor("#FF2E93")
                ),
                null,
                Shader.TileMode.CLAMP
            )
            glowPaint.shader = grad
            strokePaint.shader = grad
        }

        override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
            super.onSizeChanged(w, h, oldw, oldh)
            ensureShaders()
        }

        override fun onTouchEvent(event: MotionEvent): Boolean {
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    path.reset()
                    hasSelection = false
                    path.moveTo(event.x, event.y)
                    invalidate()
                    return true
                }
                MotionEvent.ACTION_MOVE -> {
                    path.lineTo(event.x, event.y)
                    invalidate()
                    return true
                }
                MotionEvent.ACTION_UP -> {
                    path.lineTo(event.x, event.y)
                    path.computeBounds(lastBounds, true)
                    if (lastBounds.width() > 30f && lastBounds.height() > 30f) {
                        hasSelection = true
                        onSelected(lastBounds)
                    }
                    invalidate()
                    return true
                }
            }
            return false
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            if (path.isEmpty) return
            ensureShaders()
            canvas.drawPath(path, glowPaint)
            canvas.drawPath(path, strokePaint)
        }
    }

    private class PetCanvasView(
        context: Context,
        private var shape: String,
        private var bodyColor: Int
    ) : View(context) {
        private var tick = 0
        private var walking = true
        @Volatile private var characterMovie: Movie? = null
        private val moviePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 5f
        }
        private val mainHandler = Handler(Looper.getMainLooper())

        init {
            loadCharacterMovieAsync(shape)
        }

        // Load & decode GIF strictly on background thread to prevent UI thread ANR
        private fun loadCharacterMovieAsync(targetShape: String) {
            val assetName = when (targetShape) {
                "anime_boy" -> "characters/anime_boy.gif"
                "anime_girl" -> "characters/anime_girl.gif"
                "anime_girl_hands" -> "characters/anime_girl_hands.gif"
                "anime_girl_standing" -> "characters/anime_girl_standing.gif"
                else -> "characters/anime_couple.gif"
            }
            Thread {
                val decoded = try {
                    context.assets.open(assetName).use { Movie.decodeStream(it) }
                } catch (_: Exception) {
                    null
                }
                mainHandler.post {
                    if (shape == targetShape) {
                        characterMovie = decoded
                        invalidate()
                    }
                }
            }.start()
        }

        fun updateStyle(newShape: String, newColor: Int) {
            val shapeChanged = shape != newShape
            shape = newShape
            bodyColor = newColor
            if (shapeChanged) {
                loadCharacterMovieAsync(newShape)
            }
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
            val bob = (sin(tick * 0.25) * 5f).toFloat()
            val movie = characterMovie
            if (movie != null && movie.width() > 0 && movie.height() > 0) {
                try {
                    val duration = movie.duration().coerceAtLeast(1)
                    movie.setTime((SystemClock.uptimeMillis() % duration).toInt())
                    val scale = minOf(w / movie.width().toFloat(), h / movie.height().toFloat())
                    val drawW = movie.width() * scale
                    val drawH = movie.height() * scale
                    canvas.save()
                    canvas.translate((w - drawW) / 2f, (h - drawH) / 2f)
                    canvas.scale(scale, scale)
                    movie.draw(canvas, 0f, 0f, moviePaint)
                    canvas.restore()
                } catch (_: Exception) { }
                // Moderate frame pacing (80ms ~12fps) keeps animations smooth without saturating main thread
                postInvalidateDelayed(80L)
                return
            }

            // Fallback glowing neon robot orb while GIF finishes loading
            canvas.save()
            canvas.translate(0f, bob)
            paint.color = Color.argb(90, Color.red(bodyColor), Color.green(bodyColor), Color.blue(bodyColor))
            canvas.drawCircle(cx, cy, 56f, paint)
            paint.color = bodyColor
            canvas.drawCircle(cx, cy, 42f, paint)
            paint.color = Color.parseColor("#0A0B14")
            canvas.drawCircle(cx, cy, 28f, paint)
            paint.color = Color.parseColor("#00F0FF")
            canvas.drawCircle(cx - 11f, cy, 6f, paint)
            canvas.drawCircle(cx + 11f, cy, 6f, paint)
            canvas.restore()
        }
    }
}
