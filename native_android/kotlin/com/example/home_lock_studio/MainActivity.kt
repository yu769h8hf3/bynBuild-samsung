package com.example.home_lock_studio

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.provider.MediaStore
import android.app.WallpaperManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.view.View
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Toast
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.OpenableColumns
import android.provider.Settings
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import java.util.Locale
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.home_lock_studio/native"
    private val pickAudioReq = 7301
    private var pendingAudioResult: MethodChannel.Result? = null
    private val voiceReq = 7302
    private var pendingVoiceResult: MethodChannel.Result? = null
    private var inlineSpeechRecognizer: android.speech.SpeechRecognizer? = null
    private var nativeChannel: MethodChannel? = null
    private var overlayVoicePending = false
    private val audioPermReq = 7303
    private val robotMicPermReq = 7306
    private var pendingRobotMicPermissionResult: MethodChannel.Result? = null
    private var pendingScanResult: MethodChannel.Result? = null
    private val imgPermReq = 7304
    private var pendingImgResult: MethodChannel.Result? = null
    private val vidPermReq = 7305
    private var pendingVidResult: MethodChannel.Result? = null
    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean = false

    private val samsungPackages = listOf(
        "com.samsung.android.goodlock",
        "yuh.yuh.finelock",
        "com.samsung.android.themedesigner",
        "com.samsung.systemui.lockstar",
        "com.samsung.android.app.clockface"
    )

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        overlayActionHandled = false
        maybeStartOverlayVoiceCapture()
        handleOverlayActionIntent()
    }

    override fun onPostResume() {
        super.onPostResume()
        maybeStartOverlayVoiceCapture()
        handleOverlayActionIntent()
    }

    private var overlayActionHandled = false

    private fun handleOverlayActionIntent() {
        if (overlayActionHandled) return
        val i = intent ?: return
        when {
            i.getBooleanExtra("openAppPicker", false) -> {
                i.removeExtra("openAppPicker"); overlayActionHandled = true; showInstalledApps()
            }
            i.getBooleanExtra("openTranslator", false) -> {
                i.removeExtra("openTranslator"); overlayActionHandled = true
                Toast.makeText(this, "تم فتح المترجم — الصق أو شارك النص المحدد ✨", Toast.LENGTH_SHORT).show()
            }
            i.getBooleanExtra("openBotTab", false) -> {
                i.removeExtra("openBotTab"); overlayActionHandled = true
                Toast.makeText(this, "تم فتح المساعد الذكي 💙", Toast.LENGTH_SHORT).show()
            }
            i.getBooleanExtra("openTasks", false) -> {
                i.removeExtra("openTasks"); overlayActionHandled = true
            }
            i.getBooleanExtra("openDrawPad", false) -> {
                i.removeExtra("openDrawPad"); overlayActionHandled = true
            }
            i.getBooleanExtra("openScreenShare", false) -> {
                i.removeExtra("openScreenShare"); overlayActionHandled = true
            }
        }
    }

    private data class AppEntry(
        val label: String,
        val packageName: String,
        val className: String,
        val icon: android.graphics.drawable.Drawable?
    )

    private fun showInstalledApps() {
        if (isFinishing || isDestroyed) return
        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val cardOuter = android.widget.FrameLayout(this).apply {
            setPadding(dp(2), dp(2), dp(2), dp(2))
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    Color.parseColor("#00F0FF"),
                    Color.parseColor("#9D4EDD"),
                    Color.parseColor("#FF2E93")
                )
            ).apply { cornerRadius = dp(24).toFloat() }
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(Color.parseColor("#F20D0F1E"))
                cornerRadius = dp(22).toFloat()
            }
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = android.view.Gravity.CENTER_VERTICAL
        }
        val titleTv = android.widget.TextView(this).apply {
            text = "Open App"
            setTextColor(Color.WHITE)
            textSize = 18f
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.DEFAULT, android.graphics.Typeface.BOLD)
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        val closeBtn = android.widget.TextView(this).apply {
            text = "✕"
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 18f
            setPadding(dp(10), dp(4), dp(6), dp(4))
        }
        header.addView(titleTv)
        header.addView(closeBtn)
        card.addView(header)

        val searchInput = EditText(this).apply {
            hint = "Search apps..."
            setHintTextColor(Color.parseColor("#94A3B8"))
            setTextColor(Color.WHITE)
            textSize = 14f
            isSingleLine = true
            setPadding(dp(14), dp(10), dp(14), dp(10))
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(Color.parseColor("#181C32"))
                cornerRadius = dp(18).toFloat()
                setStroke(1, Color.argb(90, 0, 240, 255))
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(10)
                bottomMargin = dp(12)
            }
        }
        card.addView(searchInput)

        val loadingTv = android.widget.TextView(this).apply {
            text = "جاري تحميل التطبيقات..."
            setTextColor(Color.parseColor("#A5B4FC"))
            textSize = 13f
            gravity = android.view.Gravity.CENTER
            setPadding(dp(8), dp(28), dp(8), dp(28))
        }
        card.addView(loadingTv)

        val scroll = android.widget.ScrollView(this).apply {
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(360)
            )
        }
        val gridContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        scroll.addView(gridContainer)
        card.addView(scroll)
        cardOuter.addView(card)

        val dialog = AlertDialog.Builder(this)
            .setView(cardOuter)
            .create()
        dialog.window?.setBackgroundDrawable(android.graphics.drawable.ColorDrawable(Color.TRANSPARENT))
        closeBtn.setOnClickListener { try { dialog.dismiss() } catch (_: Exception) { } }
        try {
            dialog.show()
        } catch (_: Exception) {
            return
        }

        // Load installed apps & icons on a background thread to completely prevent ANR!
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
                            AppEntry(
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

            runOnUiThread {
                if (isFinishing || isDestroyed || !dialog.isShowing) return@runOnUiThread
                loadingTv.visibility = View.GONE
                if (loaded.isEmpty()) {
                    loadingTv.text = "لم أجد تطبيقات قابلة للفتح"
                    loadingTv.visibility = View.VISIBLE
                    return@runOnUiThread
                }
                scroll.visibility = View.VISIBLE

                fun renderGrid(filter: String) {
                    gridContainer.removeAllViews()
                    val q = filter.trim().lowercase(Locale.getDefault())
                    val items = if (q.isEmpty()) loaded else loaded.filter {
                        it.label.lowercase(Locale.getDefault()).contains(q)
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
                                ).apply { bottomMargin = dp(10) }
                            }
                            gridContainer.addView(rowLayout)
                        }
                        val cell = LinearLayout(this).apply {
                            orientation = LinearLayout.VERTICAL
                            gravity = android.view.Gravity.CENTER_HORIZONTAL
                            setPadding(dp(4), dp(8), dp(4), dp(8))
                            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                            setOnClickListener {
                                try {
                                    dialog.dismiss()
                                    val launch = Intent(Intent.ACTION_MAIN)
                                        .addCategory(Intent.CATEGORY_LAUNCHER)
                                        .setClassName(entry.packageName, entry.className)
                                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    startActivity(launch)
                                } catch (_: Exception) {
                                    Toast.makeText(this@MainActivity, "تعذّر فتح التطبيق", Toast.LENGTH_SHORT).show()
                                }
                            }
                        }
                        val iconBox = android.widget.FrameLayout(this).apply {
                            layoutParams = LinearLayout.LayoutParams(dp(50), dp(50))
                            setPadding(dp(6), dp(6), dp(6), dp(6))
                            background = android.graphics.drawable.GradientDrawable().apply {
                                setColor(Color.parseColor("#181C32"))
                                cornerRadius = dp(14).toFloat()
                                setStroke(1, Color.argb(65, 157, 78, 221))
                            }
                        }
                        val img = android.widget.ImageView(this).apply {
                            layoutParams = android.widget.FrameLayout.LayoutParams(
                                android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                                android.widget.FrameLayout.LayoutParams.MATCH_PARENT
                            )
                            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
                            if (entry.icon != null) setImageDrawable(entry.icon)
                        }
                        iconBox.addView(img)
                        val lbl = android.widget.TextView(this).apply {
                            text = entry.label
                            setTextColor(Color.WHITE)
                            textSize = 10.5f
                            maxLines = 1
                            ellipsize = android.text.TextUtils.TruncateAt.END
                            gravity = android.view.Gravity.CENTER
                            setPadding(dp(2), dp(5), dp(2), 0)
                        }
                        cell.addView(iconBox)
                        cell.addView(lbl)
                        rowLayout?.addView(cell)
                    }
                    // Pad trailing row
                    val rem = items.size % cols
                    if (rem != 0 && rowLayout != null) {
                        for (k in 0 until (cols - rem)) {
                            rowLayout?.addView(View(this).apply {
                                layoutParams = LinearLayout.LayoutParams(0, 1, 1f)
                            })
                        }
                    }
                }

                renderGrid("")
                searchInput.addTextChangedListener(object : android.text.TextWatcher {
                    override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                    override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                        renderGrid(s?.toString() ?: "")
                    }
                    override fun afterTextChanged(s: android.text.Editable?) {}
                })
            }
        }.start()
    }


    private fun startInlineVoiceInput(lang: String, result: MethodChannel.Result) {
        if (checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(android.Manifest.permission.RECORD_AUDIO), 4411)
            result.error("NO_MIC_PERMISSION", "اسمح بإذن الميكروفون الأول وجرّب تاني", null)
            return
        }
        val hasOnDevice = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            android.speech.SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        if (!hasOnDevice && !android.speech.SpeechRecognizer.isRecognitionAvailable(this)) {
            result.error("VOICE_UNAVAILABLE", "التعرف على الصوت غير متاح على الجهاز", null)
            return
        }
        try {
            pendingVoiceResult?.let {
                try { it.success("") } catch (_: Exception) { }
            }
            pendingVoiceResult = result
            inlineSpeechRecognizer?.destroy()
            val recognizer = if (hasOnDevice) {
                android.speech.SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            } else {
                android.speech.SpeechRecognizer.createSpeechRecognizer(this)
            }
            inlineSpeechRecognizer = recognizer.also { sr ->
                sr.setRecognitionListener(object : android.speech.RecognitionListener {
                    override fun onReadyForSpeech(params: android.os.Bundle?) {}
                    override fun onBeginningOfSpeech() {}
                    override fun onRmsChanged(rmsdB: Float) {}
                    override fun onBufferReceived(buffer: ByteArray?) {}
                    override fun onEndOfSpeech() {}
                    override fun onPartialResults(partialResults: android.os.Bundle?) {
                        val partial = partialResults?.getStringArrayList(android.speech.SpeechRecognizer.RESULTS_RECOGNITION)
                            ?.firstOrNull()?.trim().orEmpty()
                        if (partial.isNotEmpty()) {
                            runOnUiThread {
                                try { nativeChannel?.invokeMethod("onVoicePartial", partial) } catch (_: Exception) { }
                            }
                        }
                    }
                    override fun onResults(results: android.os.Bundle?) {
                        val spoken = results?.getStringArrayList(android.speech.SpeechRecognizer.RESULTS_RECOGNITION)
                            ?.firstOrNull()?.trim().orEmpty()
                        val cb = pendingVoiceResult
                        pendingVoiceResult = null
                        try { cb?.success(spoken) } catch (_: Exception) { }
                    }
                    override fun onError(error: Int) {
                        val cb = pendingVoiceResult
                        pendingVoiceResult = null
                        val offlineHint = when (error) {
                            android.speech.SpeechRecognizer.ERROR_NETWORK,
                            android.speech.SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
                            android.speech.SpeechRecognizer.ERROR_SERVER,
                            android.speech.SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                            android.speech.SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
                                "التعرف الصوتي بدون نت يحتاج تفعيل حزمة اللغة ($lang) من إعدادات الصوت في الجهاز"
                            else -> null
                        }
                        if (offlineHint != null) {
                            try { cb?.error("OFFLINE_VOICE_ERR", offlineHint, null) } catch (_: Exception) { }
                        } else {
                            try { cb?.success("") } catch (_: Exception) { }
                        }
                    }
                    override fun onEvent(eventType: Int, params: android.os.Bundle?) {}
                })
            }
            val speechIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, lang)
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            inlineSpeechRecognizer?.startListening(speechIntent)
        } catch (e: Exception) {
            pendingVoiceResult = null
            try { result.error("VOICE_ERROR", "تعذّر تشغيل الميكروفون المباشر", null) } catch (_: Exception) { }
        }
    }

    private fun maybeStartOverlayVoiceCapture() {
        if (!intent.getBooleanExtra("openBotVoice", false) || overlayVoicePending) return
        intent.removeExtra("openBotVoice")
        overlayVoicePending = true
        try {
            val speechIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-EG")
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "ar-EG")
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PROMPT, "اتكلم مع الشخصية")
            }
            @Suppress("DEPRECATION")
            startActivityForResult(speechIntent, voiceReq)
        } catch (_: Exception) {
            overlayVoicePending = false
            nativeChannel?.invokeMethod("voiceTranscript", "")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        try {
            tts = TextToSpeech(this) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    val res = tts?.setLanguage(Locale("ar"))
                    ttsReady = (res != TextToSpeech.LANG_MISSING_DATA && res != TextToSpeech.LANG_NOT_SUPPORTED)
                    if (!ttsReady) {
                        tts?.setLanguage(Locale.getDefault())
                        ttsReady = true
                    }
                }
            }
        } catch (_: Exception) {
        }

        nativeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        nativeChannel?.setMethodCallHandler { call, result ->
                when (call.method) {
                    "setWallpaper" -> {
                        val path = call.argument<String>("path")
                        val target = call.argument<String>("target") ?: "both"
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "مسار الصورة غير صالح", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val bitmap = BitmapFactory.decodeFile(path)
                                if (bitmap == null) {
                                    runOnUiThread {
                                        result.error("DECODE_ERROR", "تعذّر قراءة ملف الصورة", null)
                                    }
                                    return@Thread
                                }
                                val manager = WallpaperManager.getInstance(applicationContext)
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                                    when (target) {
                                        "home" -> manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_SYSTEM)
                                        "lock" -> manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_LOCK)
                                        else -> {
                                            manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_SYSTEM)
                                            manager.setBitmap(bitmap, null, true, WallpaperManager.FLAG_LOCK)
                                        }
                                    }
                                } else {
                                    manager.setBitmap(bitmap)
                                }
                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("WALLPAPER_ERROR", e.localizedMessage ?: "فشل تعيين الخلفية", null)
                                }
                            }
                        }.start()
                    }

                    "applyLiveWallpaper" -> {
                        try {
                            saveLockPrefs(call)
                            val intent = Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER).apply {
                                putExtra(
                                    WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT,
                                    ComponentName(this@MainActivity, StudioLiveWallpaperService::class.java)
                                )
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("LIVE_WALLPAPER_ERROR", e.localizedMessage ?: "تعذّر فتح الخلفية الحيّة", null)
                        }
                    }

                    "hasOverlayPermission" -> {
                        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.canDrawOverlays(this)
                        } else {
                            true
                        }
                        result.success(granted)
                    }

                    "requestOverlayPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                        }
                        result.success(true)
                    }

                    "startLockOverlay" -> {
                        try {
                            saveLockPrefs(call)
                            val preview = call.argument<Boolean>("preview") ?: false
                            val serviceIntent = Intent(this, LockOverlayService::class.java).apply {
                                action = if (preview) LockOverlayService.ACTION_PREVIEW else LockOverlayService.ACTION_START
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(serviceIntent)
                            } else {
                                startService(serviceIntent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("OVERLAY_ERROR", e.localizedMessage ?: "تعذّر تشغيل شاشة القفل الكاملة", null)
                        }
                    }

                    "stopLockOverlay" -> {
                        val serviceIntent = Intent(this, LockOverlayService::class.java).apply {
                            action = LockOverlayService.ACTION_STOP
                        }
                        startService(serviceIntent)
                        result.success(true)
                    }

                    "isLockOverlayRunning" -> {
                        result.success(LockOverlayService.isRunning)
                    }

                    "pickAudioFile" -> {
                        pendingAudioResult?.success(null)
                        pendingAudioResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "audio/*"
                        }
                        startActivityForResult(intent, pickAudioReq)
                    }

                    "playSong" -> {
                        try {
                            val path = call.argument<String>("path") ?: ""
                            val title = call.argument<String>("title") ?: "أغنية"
                            val lyrics = call.argument<String>("lyrics") ?: ""
                            val svc = Intent(this, MusicLyricsService::class.java).apply {
                                action = MusicLyricsService.ACTION_PLAY
                                putExtra("path", path)
                                putExtra("title", title)
                                putExtra("lyrics", lyrics)
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(svc)
                            } else {
                                startService(svc)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("MUSIC_ERROR", e.localizedMessage ?: "تعذّر تشغيل الأغنية", null)
                        }
                    }

                    "togglePlayPause" -> {
                        val svc = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_TOGGLE
                        }
                        startService(svc)
                        result.success(true)
                    }

                    "seekMusic" -> {
                        val ms = call.argument<Number>("ms")?.toInt() ?: 0
                        val svc = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_SEEK
                            putExtra("ms", ms)
                        }
                        startService(svc)
                        result.success(true)
                    }

                    "stopMusic" -> {
                        val svc = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_STOP
                        }
                        startService(svc)
                        result.success(true)
                    }

                    "setFloatingLyrics" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val svc = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_FLOATING
                            putExtra("enabled", enabled)
                        }
                        if (enabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(svc)
                        } else {
                            startService(svc)
                        }
                        result.success(true)
                    }

                    "getMusicState" -> {
                        val mPrefs = getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                        result.success(
                            mapOf(
                                "isPlaying" to MusicLyricsService.isPlaying,
                                "positionMs" to MusicLyricsService.positionMs,
                                "durationMs" to MusicLyricsService.durationMs,
                                "title" to MusicLyricsService.currentTitle,
                                "currentPath" to MusicLyricsService.currentPath,
                                "currentLyric" to MusicLyricsService.currentLyric,
                                "lyricOffsetMs" to MusicLyricsService.lyricOffsetMs,
                                "floatingTransparent" to MusicLyricsService.floatingTransparent,
                                "repeatMode" to MusicLyricsService.repeatMode,
                                "shuffle" to mPrefs.getBoolean("shuffle", false),
                                "completedSeq" to MusicLyricsService.completedSeq,
                                "widgetNavSeq" to mPrefs.getInt("widgetNavSeq", 0),
                                "widgetNavDir" to mPrefs.getInt("widgetNavDir", 0),
                                "floatingEnabled" to MusicLyricsService.floatingEnabled
                            )
                        )
                    }




                    "syncMusicQueue" -> {
                        try {
                            val rawList = call.argument<List<Map<String, Any?>>>("songs") ?: emptyList()
                            val arr = org.json.JSONArray()
                            for (item in rawList) {
                                val obj = org.json.JSONObject()
                                obj.put("title", item["title"]?.toString() ?: "أغنية")
                                obj.put("path", item["path"]?.toString() ?: "")
                                obj.put("lyrics", item["lyrics"]?.toString() ?: "")
                                arr.put(obj)
                            }
                            getSharedPreferences("studio_music_prefs", Context.MODE_PRIVATE)
                                .edit()
                                .putString("songQueueJson", arr.toString())
                                .apply()
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }


                    "getBatteryLevel" -> {
                        val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                        val level = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                        result.success(if (level in 0..100) level else -1)
                    }

                    "getInstalledSamsungApps" -> {
                        val map = HashMap<String, Boolean>()
                        for (pkg in samsungPackages) {
                            map[pkg] = isPackageInstalled(pkg)
                        }
                        result.success(map)
                    }

                    "launchApp" -> {
                        val pkg = call.argument<String>("packageName")
                        val fallbackUrl = call.argument<String>("fallbackUrl")
                        if (pkg.isNullOrBlank()) {
                            result.error("INVALID_PACKAGE", "اسم الحزمة غير صالح", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val launchIntent = packageManager.getLaunchIntentForPackage(pkg)
                            if (launchIntent != null) {
                                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(launchIntent)
                                result.success("launched")
                            } else if (!fallbackUrl.isNullOrBlank()) {
                                val storeIntent = Intent(Intent.ACTION_VIEW, Uri.parse(fallbackUrl)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(storeIntent)
                                result.success("store")
                            } else {
                                result.success("missing")
                            }
                        } catch (e: Exception) {
                            result.error("LAUNCH_ERROR", e.localizedMessage ?: "تعذّر فتح التطبيق", null)
                        }
                    }

                    "startRobotOverlay" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                                result.error("NO_PERMISSION", "يرجى تفعيل إذن الظهور فوق التطبيقات أولاً", null)
                                return@setMethodCallHandler
                            }
                            val intent = Intent(this, RobotOverlayService::class.java).apply {
                                action = RobotOverlayService.ACTION_START
                                putExtra("shape", call.argument<String>("shape") ?: "robot")
                                putExtra("name", call.argument<String>("name") ?: "روبو")
                                putExtra("color", call.argument<Number>("color")?.toLong()?.toInt() ?: -8631041)
                                putExtra("bubbleBgColor", call.argument<Number>("bubbleBgColor")?.toLong()?.toInt() ?: -585886686)
                                putExtra("roaming", call.argument<Boolean>("roaming") ?: true)
                                putExtra("greeting", call.argument<String>("greeting"))
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("ROBOT_ERROR", e.localizedMessage ?: "تعذّر تشغيل الروبوت", null)
                        }
                    }

                    "updateRobotConfig" -> {
                        if (RobotOverlayService.isRunning) {
                            val intent = Intent(this, RobotOverlayService::class.java).apply {
                                action = RobotOverlayService.ACTION_UPDATE
                                putExtra("shape", call.argument<String>("shape") ?: "robot")
                                putExtra("name", call.argument<String>("name") ?: "روبو")
                                putExtra("color", call.argument<Number>("color")?.toLong()?.toInt() ?: -8631041)
                                putExtra("bubbleBgColor", call.argument<Number>("bubbleBgColor")?.toLong()?.toInt() ?: -585886686)
                                putExtra("roaming", call.argument<Boolean>("roaming") ?: true)
                            }
                            startService(intent)
                        }
                        result.success(true)
                    }

                    "robotSay" -> {
                        val text = call.argument<String>("text") ?: ""
                        if (RobotOverlayService.isRunning && text.isNotBlank()) {
                            val intent = Intent(this, RobotOverlayService::class.java).apply {
                                action = RobotOverlayService.ACTION_SAY
                                putExtra("text", text)
                            }
                            startService(intent)
                        }
                        result.success(true)
                    }

                    "stopRobotOverlay" -> {
                        try {
                            val intent = Intent(this, RobotOverlayService::class.java).apply {
                                action = RobotOverlayService.ACTION_STOP
                            }
                            startService(intent)
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }

                    "isRobotOverlayRunning" -> {
                        result.success(RobotOverlayService.isRunning)
                    }

                    "requestRobotMicPermission" -> {
                        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                            result.success(true)
                        } else {
                            pendingRobotMicPermissionResult = result
                            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), robotMicPermReq)
                        }
                    }

                    "startVoiceInput" -> {
                        val lang = call.argument<String>("lang") ?: "ar-EG"
                        startInlineVoiceInput(lang, result)
                    }

                    "clearAppCache" -> {
                        Thread {
                            var freedBytes = 0L
                            fun deleteDirContents(dir: File?) {
                                if (dir == null || !dir.exists()) return
                                dir.listFiles()?.forEach { f ->
                                    try {
                                        if (f.isDirectory) {
                                            deleteDirContents(f)
                                            f.delete()
                                        } else {
                                            freedBytes += f.length()
                                            f.delete()
                                        }
                                    } catch (_: Exception) { }
                                }
                            }
                            deleteDirContents(cacheDir)
                            deleteDirContents(externalCacheDir)
                            val freedMb = (freedBytes / (1024.0 * 1024.0))
                            runOnUiThread {
                                result.success(freedMb)
                            }
                        }.start()
                    }

                    "stopVoiceInput" -> {
                        try {
                            inlineSpeechRecognizer?.stopListening()
                        } catch (_: Exception) { }
                        result.success(true)
                    }

                    "downloadOfflineVoicePack" -> {
                        val lang = call.argument<String>("lang") ?: "ar-EG"
                        var triggered = false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            android.speech.SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
                        ) {
                            try {
                                val sr = android.speech.SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
                                val modelIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
                                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, lang)
                                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                }
                                sr.triggerModelDownload(modelIntent)
                                triggered = true
                            } catch (_: Exception) {
                                triggered = false
                            }
                        }
                        if (!triggered) {
                            val opened = listOf(
                                Intent("com.google.android.tts.engine.INSTALL_TTS_DATA"),
                                Intent(Settings.ACTION_VOICE_INPUT_SETTINGS),
                                Intent("android.speech.tts.engine.INSTALL_TTS_DATA"),
                                Intent(Settings.ACTION_SETTINGS)
                            ).any { candidate ->
                                try {
                                    candidate.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    startActivity(candidate)
                                    true
                                } catch (_: Exception) {
                                    false
                                }
                            }
                            result.success(if (opened) "settings" else "unavailable")
                        } else {
                            result.success("triggered")
                        }
                    }



                    "setLyricOffset" -> {
                        val ms = call.argument<Number>("offsetMs")?.toInt() ?: 0
                        val intent = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_OFFSET
                            putExtra("offsetMs", ms)
                        }
                        try { startService(intent) } catch (_: Exception) {}
                        result.success(true)
                    }

                    "setFloatingTransparent" -> {
                        val trans = call.argument<Boolean>("transparent") ?: true
                        val intent = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_STYLE
                            putExtra("transparent", trans)
                        }
                        try { startService(intent) } catch (_: Exception) {}
                        result.success(true)
                    }

                    "setRepeatMode" -> {
                        val mode = call.argument<String>("mode") ?: "off"
                        val intent = Intent(this, MusicLyricsService::class.java).apply {
                            action = MusicLyricsService.ACTION_REPEAT
                            putExtra("mode", mode)
                        }
                        try { startService(intent) } catch (_: Exception) {}
                        result.success(true)
                    }

                    "openAudioOutput" -> {
                        try {
                            val panelIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                Intent("com.android.settings.panel.action.VOLUME")
                            } else {
                                Intent(Settings.ACTION_SOUND_SETTINGS)
                            }
                            startActivity(panelIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("AUDIO_ERR", e.localizedMessage, null)
                            }
                        }
                    }

                    "botSpeak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val rawLang = call.argument<String>("lang")?.trim().orEmpty()
                        if (text.isNotBlank() && ttsReady && tts != null) {
                            try {
                                val engine = tts!!
                                val baseCode = rawLang.substringBefore("-").substringBefore("_").lowercase(Locale.US)
                                val candidates = when (baseCode) {
                                    "zh" -> listOf(Locale.SIMPLIFIED_CHINESE, Locale("zh", "CN"), Locale.TRADITIONAL_CHINESE, Locale("zh"))
                                    "ko" -> listOf(Locale.KOREA, Locale("ko", "KR"), Locale("ko"))
                                    "ja" -> listOf(Locale.JAPAN, Locale("ja", "JP"), Locale("ja"))
                                    "en" -> listOf(Locale.US, Locale.UK, Locale("en"))
                                    "ar" -> listOf(Locale("ar", "EG"), Locale("ar", "SA"), Locale("ar"))
                                    "fr" -> listOf(Locale.FRANCE, Locale("fr", "FR"), Locale("fr"))
                                    "es" -> listOf(Locale("es", "ES"), Locale("es", "US"), Locale("es"))
                                    "de" -> listOf(Locale.GERMANY, Locale("de", "DE"), Locale("de"))
                                    "it" -> listOf(Locale.ITALY, Locale("it", "IT"), Locale("it"))
                                    "ru" -> listOf(Locale("ru", "RU"), Locale("ru"))
                                    "tr" -> listOf(Locale("tr", "TR"), Locale("tr"))
                                    "pt" -> listOf(Locale("pt", "BR"), Locale("pt", "PT"), Locale("pt"))
                                    "hi" -> listOf(Locale("hi", "IN"), Locale("hi"))
                                    "ur" -> listOf(Locale("ur", "PK"), Locale("ur", "IN"), Locale("ur"))
                                    "fa" -> listOf(Locale("fa", "IR"), Locale("fa"))
                                    "nl" -> listOf(Locale("nl", "NL"), Locale("nl"))
                                    "pl" -> listOf(Locale("pl", "PL"), Locale("pl"))
                                    "sv" -> listOf(Locale("sv", "SE"), Locale("sv"))
                                    "el" -> listOf(Locale("el", "GR"), Locale("el"))
                                    "th" -> listOf(Locale("th", "TH"), Locale("th"))
                                    "vi" -> listOf(Locale("vi", "VN"), Locale("vi"))
                                    "id" -> listOf(Locale("id", "ID"), Locale("in", "ID"), Locale("id"))
                                    else -> {
                                        val parsed = if (rawLang.isNotBlank()) Locale.forLanguageTag(rawLang) else Locale("ar", "EG")
                                        listOf(parsed)
                                    }
                                }

                                var langOk = false
                                for (loc in candidates) {
                                    val chk = engine.setLanguage(loc)
                                    if (chk != TextToSpeech.LANG_MISSING_DATA && chk != TextToSpeech.LANG_NOT_SUPPORTED) {
                                        langOk = true
                                        break
                                    }
                                }

                                // Smart fallback: search installed TTS voices matching the 2-letter prefix (handles cmn-CN, kor, etc.)
                                if (!langOk && baseCode.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                                    val matchedVoice = try {
                                        engine.voices?.firstOrNull { v ->
                                            val vl = v.locale?.language?.lowercase(Locale.US).orEmpty()
                                            vl == baseCode || (baseCode == "zh" && vl == "cmn") || (baseCode == "id" && vl == "in")
                                        }
                                    } catch (_: Exception) { null }
                                    if (matchedVoice != null) {
                                        engine.voice = matchedVoice
                                        langOk = true
                                    }
                                }

                                if (langOk) {
                                    engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "tts_${System.currentTimeMillis()}")
                                    result.success(true)
                                } else {
                                    // Honest notification instead of silently trying to speak Korean/Chinese with Arabic voice!
                                    runOnUiThread {
                                        Toast.makeText(
                                            this,
                                            "حزمة نطق (${baseCode.uppercase(Locale.US)}) مش منزّلة في TTS الجهاز — نزّلها من إعدادات تحويل النص لكلام",
                                            Toast.LENGTH_LONG
                                        ).show()
                                    }
                                    try {
                                        val install = Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA).apply {
                                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        }
                                        startActivity(install)
                                    } catch (_: Exception) { }
                                    result.success(false)
                                }
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }

                    "botStopSpeak" -> {
                        tts?.stop()
                        result.success(true)
                    }

                    "extractAlbumArt" -> {
                        val path = call.argument<String>("path") ?: ""
                        if (path.isBlank() || !File(path).exists()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            var outPath: String? = null
                            val mmr = android.media.MediaMetadataRetriever()
                            try {
                                val hash = path.hashCode().toUInt().toString(16)
                                val outFile = File(cacheDir, "album_art_${hash}.jpg")
                                if (outFile.exists() && outFile.length() > 0L) {
                                    outPath = outFile.absolutePath
                                } else {
                                    mmr.setDataSource(path)
                                    val art = mmr.embeddedPicture
                                    if (art != null && art.isNotEmpty()) {
                                        outFile.writeBytes(art)
                                        outPath = outFile.absolutePath
                                    }
                                }
                            } catch (_: Exception) {
                            } finally {
                                try { mmr.release() } catch (_: Exception) {}
                            }
                            runOnUiThread { result.success(outPath) }
                        }.start()
                    }

                    "extractEmbeddedLyrics" -> {
                        val path = call.argument<String>("path") ?: ""
                        val file = File(path)
                        val lyrics = if (file.exists()) EmbeddedLyricsExtractor.extract(file) else ""
                        result.success(lyrics)
                    }

                    "scanDeviceSongs" -> {
                        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            Manifest.permission.READ_MEDIA_AUDIO
                        } else {
                            Manifest.permission.READ_EXTERNAL_STORAGE
                        }
                        if (checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) {
                            performDeviceSongScan(result)
                        } else {
                            pendingScanResult = result
                            requestPermissions(arrayOf(perm), audioPermReq)
                        }
                    }


                    "scanDeviceVideos" -> {
                        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            Manifest.permission.READ_MEDIA_VIDEO
                        } else {
                            Manifest.permission.READ_EXTERNAL_STORAGE
                        }
                        if (checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) {
                            performVideoScan(result)
                        } else {
                            pendingVidResult = result
                            requestPermissions(arrayOf(perm), vidPermReq)
                        }
                    }

                    "translateText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val source = call.argument<String>("source") ?: "en"
                        val target = call.argument<String>("target") ?: "ar"
                        OfflineTranslator.translate(
                            text = text,
                            sourceCode = source,
                            targetCode = target,
                            onSuccess = { tr -> runOnUiThread { result.success(tr) } },
                            onError = { err -> runOnUiThread { result.error("TRANSLATE_ERR", err, null) } }
                        )
                    }

                    "translateLines" -> {
                        val lines = call.argument<List<String>>("lines") ?: emptyList()
                        val source = call.argument<String>("source") ?: "en"
                        val target = call.argument<String>("target") ?: "ar"
                        OfflineTranslator.translateLines(
                            lines = lines,
                            sourceCode = source,
                            targetCode = target,
                            onSuccess = { list -> runOnUiThread { result.success(list) } },
                            onError = { err -> runOnUiThread { result.error("TRANSLATE_ERR", err, null) } }
                        )
                    }

                    "downloadTranslationModel" -> {
                        val lang = call.argument<String>("lang") ?: "en"
                        OfflineTranslator.downloadModel(
                            langCode = lang,
                            onSuccess = { runOnUiThread { result.success(true) } },
                            onError = { err -> runOnUiThread { result.error("MODEL_ERR", err, null) } }
                        )
                    }

                    "deleteTranslationModel" -> {
                        val lang = call.argument<String>("lang") ?: "en"
                        OfflineTranslator.deleteModel(
                            langCode = lang,
                            onSuccess = { runOnUiThread { result.success(true) } },
                            onError = { err -> runOnUiThread { result.error("MODEL_ERR", err, null) } }
                        )
                    }

                    "getDownloadedTranslationModels" -> {
                        OfflineTranslator.getDownloadedModels(
                            onSuccess = { list -> runOnUiThread { result.success(list) } },
                            onError = { err -> runOnUiThread { result.error("MODEL_ERR", err, null) } }
                        )
                    }

                    "openVideoEditor" -> {
                        val path = call.argument<String>("path") ?: ""
                        val title = call.argument<String>("title") ?: "فيديو"
                        try {
                            val intent = Intent(this, VideoEditorActivity::class.java).apply {
                                putExtra("path", path)
                                putExtra("title", title)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("VIDEO_ERR", e.localizedMessage, null)
                        }
                    }

                    "openWallpaperPicker" -> {
                        try {
                            val intent = Intent(Intent.ACTION_SET_WALLPAPER)
                            startActivity(Intent.createChooser(intent, "اختر الخلفية"))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INTENT_ERROR", e.localizedMessage, null)
                        }
                    }

                    "openDisplaySettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_DISPLAY_SETTINGS)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INTENT_ERROR", e.localizedMessage, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == voiceReq) {
            val matches = if (resultCode == Activity.RESULT_OK && data != null) {
                data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            } else null
            val spoken = matches?.firstOrNull()?.trim().orEmpty()
            val res = pendingVoiceResult
            pendingVoiceResult = null
            if (res != null) {
                res.success(spoken.ifBlank { null })
            } else if (overlayVoicePending) {
                overlayVoicePending = false
                if (spoken.isNotBlank()) {
                    nativeChannel?.invokeMethod("voiceTranscript", spoken)
                }
            }
            return
        }
        if (requestCode == pickAudioReq) {
            val res = pendingAudioResult
            pendingAudioResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                res?.success(null)
                return
            }
            val uri = data.data!!
            Thread {
                try {
                    val displayName = getFileName(uri) ?: "song_${System.currentTimeMillis()}.mp3"
                    val dir = File(filesDir, "songs")
                    if (!dir.exists()) dir.mkdirs()
                    val safeName = "song_${System.currentTimeMillis()}_" + displayName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                    val dest = File(dir, safeName)
                    contentResolver.openInputStream(uri)?.use { input ->
                        dest.outputStream().use { output ->
                            input.copyTo(output)
                        }
                    }
                    val title = displayName.substringBeforeLast(".")
                    val embeddedLyrics = EmbeddedLyricsExtractor.extract(dest)
                    runOnUiThread {
                        res?.success(
                            mapOf(
                                "path" to dest.absolutePath,
                                "title" to title,
                                "lyrics" to embeddedLyrics
                            )
                        )
                    }
                } catch (e: Exception) {
                    runOnUiThread {
                        res?.error("PICK_ERROR", e.localizedMessage ?: "تعذّر استيراد ملف الصوت", null)
                    }
                }
            }.start()
        }
    }

    private fun getFileName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (cursor.moveToFirst() && idx >= 0) cursor.getString(idx) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun saveLockPrefs(call: io.flutter.plugin.common.MethodCall) {
        val prefs = getSharedPreferences("studio_lock_prefs", Context.MODE_PRIVATE)
        val editor = prefs.edit()
        editor.putString("bgPath", call.argument<String>("bgPath"))
        editor.putString("clockStyle", call.argument<String>("clockStyle") ?: "stacked")
        editor.putFloat("clockSize", call.argument<Number>("clockSize")?.toFloat() ?: 52f)
        editor.putFloat("clockY", call.argument<Number>("clockY")?.toFloat() ?: 0.08f)
        editor.putFloat("scrimOpacity", call.argument<Number>("scrimOpacity")?.toFloat() ?: 0.22f)
        editor.putInt("clockColor", call.argument<Number>("clockColor")?.toLong()?.toInt() ?: -1)
        editor.putBoolean("showDate", call.argument<Boolean>("showDate") ?: true)
        editor.putBoolean("showSeconds", call.argument<Boolean>("showSeconds") ?: false)
        editor.putBoolean("showLogo", call.argument<Boolean>("showLogo") ?: true)
        editor.putString("logoIcon", call.argument<String>("logoIcon") ?: "✦")
        editor.putString("logoText", call.argument<String>("logoText") ?: "ستايل هوم")
        editor.putString("notificationStyle", call.argument<String>("notificationStyle") ?: "compact")
        editor.apply()
    }

    private fun isPackageInstalled(packageName: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onDestroy() {
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == imgPermReq) {
            val res = pendingImgResult
            pendingImgResult = null
            if (res == null) return
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                performPhotoScan(res)
            } else {
                res.error("PERMISSION_DENIED", "يرجى السماح بالوصول للصور", null)
            }
            return
        }
        if (requestCode == vidPermReq) {
            val res = pendingVidResult
            pendingVidResult = null
            if (res == null) return
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                performVideoScan(res)
            } else {
                res.error("PERMISSION_DENIED", "يرجى السماح بالوصول للفيديوهات", null)
            }
            return
        }
        if (requestCode == robotMicPermReq) {
            val res = pendingRobotMicPermissionResult
            pendingRobotMicPermissionResult = null
            res?.success(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
            return
        }
        if (requestCode == audioPermReq) {
            val res = pendingScanResult
            pendingScanResult = null
            if (res == null) return
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                performDeviceSongScan(res)
            } else {
                res.error("PERMISSION_DENIED", "يرجى السماح بالوصول للملفات الصوتية لاستيراد الأغاني", null)
            }
        }
    }

    private fun performDeviceSongScan(result: MethodChannel.Result) {
        Thread {
            try {
                val found = mutableListOf<Map<String, String>>()
                val seenPaths = mutableSetOf<String>()
                val projection = arrayOf(
                    MediaStore.Audio.Media.TITLE,
                    MediaStore.Audio.Media.DISPLAY_NAME,
                    MediaStore.Audio.Media.DATA,
                    MediaStore.Audio.Media.IS_MUSIC,
                    MediaStore.Audio.Media.DURATION
                )
                val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0"
                val sortOrder = "${MediaStore.Audio.Media.DATE_ADDED} DESC"
                val blockedPathHints = listOf(
                    "/call", "/recordings/call", "callrecord", "call_record",
                    "voice notes", "whatsapp audio", "telegram audio",
                    "/notifications/", "/ringtones/", "/alarms/",
                    "voicerecorder", "voice_recorder", "sounds/voice"
                )
                val blockedNameHints = listOf(
                    "تسجيل المكالمة", "مكالمة", "تسجيل صوتي",
                    "call recording", "call_", "aud-", "ptt-",
                    "whatsapp", "voice_note", "voice note", "recording_"
                )
                contentResolver.query(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    projection,
                    selection,
                    null,
                    sortOrder
                )?.use { cursor ->
                    val titleIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TITLE)
                    val nameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
                    val dataIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
                    val durIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DURATION)
                    while (cursor.moveToNext()) {
                        val path = if (dataIdx >= 0) cursor.getString(dataIdx) else null
                        if (path.isNullOrBlank() || !seenPaths.add(path)) continue
                        val duration = if (durIdx >= 0) cursor.getLong(durIdx) else 0L
                        if (duration in 1L..29999L) continue
                        val lowerPath = path.lowercase()
                        if (blockedPathHints.any { lowerPath.contains(it) }) continue
                        val file = File(path)
                        if (!file.exists() || !file.canRead()) continue
                        val rawTitle = if (titleIdx >= 0) cursor.getString(titleIdx) else null
                        val dispName = if (nameIdx >= 0) cursor.getString(nameIdx) else null
                        val title = when {
                            !rawTitle.isNullOrBlank() && rawTitle != "<unknown>" -> rawTitle
                            !dispName.isNullOrBlank() -> dispName.substringBeforeLast(".")
                            else -> file.nameWithoutExtension
                        }
                        val lowerTitle = (title + " " + (dispName ?: "")).lowercase()
                        if (blockedNameHints.any { lowerTitle.contains(it) }) continue
                        val lyrics = EmbeddedLyricsExtractor.extract(file)
                        found.add(
                            mapOf(
                                "title" to title,
                                "path" to path,
                                "lyrics" to lyrics
                            )
                        )
                    }
                }
                runOnUiThread { result.success(found) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("SCAN_ERROR", e.localizedMessage ?: "تعذّر قراءة أغاني الجهاز", null)
                }
            }
        }.start()
    }

    private fun performPhotoScan(result: MethodChannel.Result) {
        Thread {
            try {
                val found = mutableListOf<Map<String, String>>()
                val projection = arrayOf(
                    MediaStore.Images.Media.DISPLAY_NAME,
                    MediaStore.Images.Media.DATA,
                    MediaStore.Images.Media.DATE_ADDED
                )
                contentResolver.query(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    projection,
                    null,
                    null,
                    "${MediaStore.Images.Media.DATE_ADDED} DESC"
                )?.use { cursor ->
                    val nameIdx = cursor.getColumnIndex(MediaStore.Images.Media.DISPLAY_NAME)
                    val dataIdx = cursor.getColumnIndex(MediaStore.Images.Media.DATA)
                    while (cursor.moveToNext() && found.size < 250) {
                        val path = if (dataIdx >= 0) cursor.getString(dataIdx) else null
                        if (path.isNullOrBlank()) continue
                        val file = File(path)
                        if (!file.exists() || !file.canRead()) continue
                        val title = (if (nameIdx >= 0) cursor.getString(nameIdx) else null) ?: file.name
                        found.add(mapOf("title" to title, "path" to path))
                    }
                }
                runOnUiThread { result.success(found) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("PHOTO_SCAN_ERR", e.localizedMessage ?: "تعذّر قراءة الصور", null)
                }
            }
        }.start()
    }

    private fun performVideoScan(result: MethodChannel.Result) {
        Thread {
            try {
                val found = mutableListOf<Map<String, String>>()
                val projection = arrayOf(
                    MediaStore.Video.Media.TITLE,
                    MediaStore.Video.Media.DISPLAY_NAME,
                    MediaStore.Video.Media.DATA,
                    MediaStore.Video.Media.DURATION
                )
                contentResolver.query(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                    projection,
                    null,
                    null,
                    "${MediaStore.Video.Media.DATE_ADDED} DESC"
                )?.use { cursor ->
                    val titleIdx = cursor.getColumnIndex(MediaStore.Video.Media.TITLE)
                    val nameIdx = cursor.getColumnIndex(MediaStore.Video.Media.DISPLAY_NAME)
                    val dataIdx = cursor.getColumnIndex(MediaStore.Video.Media.DATA)
                    val durIdx = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                    while (cursor.moveToNext() && found.size < 150) {
                        val path = if (dataIdx >= 0) cursor.getString(dataIdx) else null
                        if (path.isNullOrBlank()) continue
                        val file = File(path)
                        if (!file.exists() || !file.canRead()) continue
                        val rawTitle = if (titleIdx >= 0) cursor.getString(titleIdx) else null
                        val dispName = if (nameIdx >= 0) cursor.getString(nameIdx) else null
                        val title = when {
                            !rawTitle.isNullOrBlank() -> rawTitle
                            !dispName.isNullOrBlank() -> dispName.substringBeforeLast(".")
                            else -> file.nameWithoutExtension
                        }
                        val durMs = if (durIdx >= 0) cursor.getLong(durIdx) else 0L
                        found.add(mapOf("title" to title, "path" to path, "durationMs" to durMs.toString()))
                    }
                }
                runOnUiThread { result.success(found) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("VIDEO_SCAN_ERR", e.localizedMessage ?: "تعذّر قراءة الفيديوهات", null)
                }
            }
        }.start()
    }
}
