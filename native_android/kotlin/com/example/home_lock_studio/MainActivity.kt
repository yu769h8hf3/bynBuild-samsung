package com.example.home_lock_studio

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.provider.MediaStore
import android.app.WallpaperManager
import android.appwidget.AppWidgetManager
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
            i.getBooleanExtra("openTasks", false) -> {
                i.removeExtra("openTasks"); overlayActionHandled = true; showAssistantTasks()
            }
            i.getBooleanExtra("openDrawPad", false) -> {
                i.removeExtra("openDrawPad"); overlayActionHandled = true; showDrawingPad()
            }
            i.getBooleanExtra("openScreenShare", false) -> {
                i.removeExtra("openScreenShare"); overlayActionHandled = true; showScreenShareInfo()
            }
        }
    }

    private fun showInstalledApps() {
        try {
            val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            val apps = if (Build.VERSION.SDK_INT >= 33) {
                packageManager.queryIntentActivities(launcher, PackageManager.ResolveInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.queryIntentActivities(launcher, 0)
            }.filter { it.activityInfo.packageName != packageName }
                .sortedBy { it.loadLabel(packageManager).toString().lowercase(Locale.getDefault()) }
            if (apps.isEmpty()) {
                Toast.makeText(this, "لم أجد تطبيقات قابلة للفتح", Toast.LENGTH_SHORT).show(); return
            }
            val labels = apps.map { it.loadLabel(packageManager).toString() }.toTypedArray()
            AlertDialog.Builder(this)
                .setTitle("افتح تطبيق")
                .setItems(labels) { _, which ->
                    val info = apps[which].activityInfo
                    val launch = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                        .setClassName(info.packageName, info.name)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    try { startActivity(launch) } catch (_: Exception) {
                        Toast.makeText(this, "تعذّر فتح التطبيق", Toast.LENGTH_SHORT).show()
                    }
                }
                .setNegativeButton("إغلاق", null)
                .show()
        } catch (e: Exception) {
            Toast.makeText(this, "تعذّر عرض التطبيقات", Toast.LENGTH_SHORT).show()
        }
    }

    private fun showAssistantTasks() {
        val prefs = getSharedPreferences("assistant_tasks", Context.MODE_PRIVATE)
        val tasks = prefs.getStringSet("items", emptySet())?.toMutableList() ?: mutableListOf()
        val list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(28, 12, 28, 4) }
        val input = EditText(this).apply { hint = "اكتب مهمة جديدة" }
        list.addView(input)
        val taskText = if (tasks.isEmpty()) "لا توجد مهام محفوظة حالياً" else tasks.joinToString("\n") { "• $it" }
        val current = android.widget.TextView(this).apply { text = taskText; textSize = 15f; setPadding(0, 12, 0, 12) }
        list.addView(current)
        AlertDialog.Builder(this)
            .setTitle("مهامي")
            .setView(list)
            .setPositiveButton("إضافة") { _, _ ->
                val value = input.text.toString().trim()
                if (value.isNotEmpty()) {
                    tasks.add(value)
                    prefs.edit().putStringSet("items", tasks.toSet()).apply()
                    Toast.makeText(this, "تمت إضافة المهمة", Toast.LENGTH_SHORT).show()
                }
            }
            .setNeutralButton("مسح المهام") { _, _ ->
                prefs.edit().remove("items").apply()
                Toast.makeText(this, "تم مسح قائمة المهام", Toast.LENGTH_SHORT).show()
            }
            .setNegativeButton("إغلاق", null)
            .show()
    }

    private fun showDrawingPad() {
        val pad = AssistantDrawingView(this)
        val holder = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(16, 12, 16, 8)
            addView(pad, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 520))
        }
        AlertDialog.Builder(this)
            .setTitle("ارسم للمساعد")
            .setView(holder)
            .setPositiveButton("حفظ الرسم") { _, _ ->
                try {
                    val bitmap = Bitmap.createBitmap(pad.width.coerceAtLeast(1), pad.height.coerceAtLeast(1), Bitmap.Config.ARGB_8888)
                    val canvas = Canvas(bitmap)
                    canvas.drawColor(Color.WHITE)
                    pad.draw(canvas)
                    val file = File(cacheDir, "assistant_drawing_${System.currentTimeMillis()}.png")
                    file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
                    Toast.makeText(this, "تم حفظ الرسم. أرفقه في محادثة المساعد ليتمكن من مراجعته.", Toast.LENGTH_LONG).show()
                } catch (_: Exception) {
                    Toast.makeText(this, "تعذّر حفظ الرسم", Toast.LENGTH_SHORT).show()
                }
            }
            .setNeutralButton("مسح الرسم") { _, _ -> pad.clearDrawing() }
            .setNegativeButton("إغلاق", null)
            .show()
    }

    private fun showScreenShareInfo() {
        AlertDialog.Builder(this)
            .setTitle("مشاركة الشاشة")
            .setMessage("مشاركة الشاشة تحتاج موافقتك من نافذة أندرويد، كما أن فهم محتوى الشاشة وإرساله للمساعد يحتاج ربط محرك ذكاء اصطناعي يدعم الصور أو الشاشة. النسخة الحالية محلية، لذلك لم أفعّل التقاطاً خفياً للشاشة.")
            .setPositiveButton("حسناً", null)
            .show()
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

                    "updateWidget" -> {
                        try {
                            val prefs = getSharedPreferences("studio_widget_prefs", Context.MODE_PRIVATE)
                            val editor = prefs.edit()
                            editor.putString("title", call.argument<String>("title") ?: "ستايل هوم")
                            editor.putString("subtitle", call.argument<String>("subtitle") ?: "يومك سعيد")
                            editor.putString("logo", call.argument<String>("logo") ?: "✦")
                            editor.putString("style", call.argument<String>("style") ?: "dark")
                            editor.putString("clockLayout", call.argument<String>("clockLayout") ?: "samsungTransparent")
                            val bgPath = call.argument<String>("bgImagePath")
                            if (bgPath.isNullOrBlank()) editor.remove("bgImagePath") else editor.putString("bgImagePath", bgPath)
                            editor.putFloat("bgDim", call.argument<Number>("bgDim")?.toFloat() ?: 0.30f)
                            call.argument<String>("musicWidgetStyle")?.let { editor.putString("musicWidgetStyle", it) }
                            editor.putBoolean("showDate", call.argument<Boolean>("showDate") ?: true)
                            editor.putBoolean("showBattery", call.argument<Boolean>("showBattery") ?: true)
                            editor.putString("accentHex", call.argument<String>("accentHex") ?: "#7C4DFF")
                            editor.apply()

                            val appWidgetManager = AppWidgetManager.getInstance(this)
                            val ids = appWidgetManager.getAppWidgetIds(
                                ComponentName(this, StudioWidgetProvider::class.java)
                            )
                            val intent = Intent(this, StudioWidgetProvider::class.java).apply {
                                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                            }
                            sendBroadcast(intent)
                            result.success(ids.size)
                        } catch (e: Exception) {
                            result.error("WIDGET_ERROR", e.localizedMessage ?: "تعذّر تحديث الويدجت", null)
                        }
                    }

                    "requestPinWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val appWidgetManager = AppWidgetManager.getInstance(this)
                            val provider = ComponentName(this, StudioWidgetProvider::class.java)
                            if (appWidgetManager.isRequestPinAppWidgetSupported) {
                                val ok = appWidgetManager.requestPinAppWidget(provider, null, null)
                                result.success(ok)
                            } else {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }

                    "updateMusicWidget" -> {
                        try {
                            val prefs = getSharedPreferences("studio_widget_prefs", Context.MODE_PRIVATE)
                            val style = call.argument<String>("style") ?: "transparent"
                            val bgPath = call.argument<String>("bgImagePath")
                            val bgDim = call.argument<Number>("bgDim")?.toFloat() ?: 0.35f
                            val color1 = call.argument<Number>("color1")?.toInt() ?: 0xFF7C4DFF.toInt()
                            val color2 = call.argument<Number>("color2")?.toInt() ?: 0xFFEC4899.toInt()
                            val rainbow = call.argument<Boolean>("rainbow") ?: false
                            val bgOpacity = call.argument<Number>("bgOpacity")?.toFloat() ?: 0.90f
                            val ed = prefs.edit()
                                .putString("musicWidgetStyle", style)
                                .putFloat("musicBgDim", bgDim)
                                .putInt("musicColor1", color1)
                                .putInt("musicColor2", color2)
                                .putBoolean("musicRainbow", rainbow)
                                .putFloat("musicBgOpacity", bgOpacity.coerceIn(0f, 1f))
                            if (bgPath.isNullOrBlank()) ed.remove("musicBgImagePath") else ed.putString("musicBgImagePath", bgPath)
                            ed.apply()
                            val count = MusicWidgetProvider.updateAll(this)
                            result.success(count)
                        } catch (e: Exception) {
                            result.error("WIDGET_ERROR", e.localizedMessage ?: "تعذّر تحديث ويدجت الأغاني", null)
                        }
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
                            MusicWidgetProvider.updateAll(this)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    "requestPinMusicWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val appWidgetManager = AppWidgetManager.getInstance(this)
                            val provider = ComponentName(this, MusicWidgetProvider::class.java)
                            if (appWidgetManager.isRequestPinAppWidgetSupported) {
                                val ok = appWidgetManager.requestPinAppWidget(provider, null, null)
                                result.success(ok)
                            } else {
                                result.success(false)
                            }
                        } else {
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
                        try {
                            val lang = call.argument<String>("lang") ?: "ar-EG"
                            val prompt = call.argument<String>("prompt") ?: "اتكلم مع روبوت ستايل هوم..."
                            pendingVoiceResult = result
                            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, lang)
                                putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, voiceReq)
                        } catch (e: Exception) {
                            pendingVoiceResult = null
                            result.error("VOICE_ERROR", "ميزة التعرف على الصوت غير متاحة على الجهاز", null)
                        }
                    }

                    "updateMemoriesWidget" -> {
                        try {
                            val prefs = getSharedPreferences(MemoriesWidgetProvider.PREFS_NAME, Context.MODE_PRIVATE)
                            val title = call.argument<String>("title") ?: "ذكرياتي"
                            val style = call.argument<String>("style") ?: "transparent"
                            val intervalMinutes = call.argument<Number>("intervalMinutes")?.toInt() ?: 30
                            val paths = call.argument<List<String>>("paths") ?: emptyList()
                            prefs.edit()
                                .putString("title", title)
                                .putString("style", style)
                                .putInt("intervalMinutes", intervalMinutes)
                                .putString("paths", paths.joinToString("\n"))
                                .putInt("currentIndex", 0)
                                .apply()
                            MemoriesWidgetProvider.scheduleAutoRotate(this, intervalMinutes)
                            val count = MemoriesWidgetProvider.updateAll(this)
                            result.success(count)
                        } catch (e: Exception) {
                            result.error("MEMORIES_ERROR", e.localizedMessage ?: "تعذّر تحديث ويدجت الذكريات", null)
                        }
                    }

                    "requestPinMemoriesWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val appWidgetManager = AppWidgetManager.getInstance(this)
                            val provider = ComponentName(this, MemoriesWidgetProvider::class.java)
                            if (appWidgetManager.isRequestPinAppWidgetSupported) {
                                val ok = appWidgetManager.requestPinAppWidget(provider, null, null)
                                result.success(ok)
                            } else {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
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
                        val lang = call.argument<String>("lang")
                        if (text.isNotBlank() && ttsReady) {
                            try {
                                if (!lang.isNullOrBlank()) {
                                    val locale = Locale.forLanguageTag(lang)
                                    val chk = tts?.setLanguage(locale)
                                    if (chk == TextToSpeech.LANG_MISSING_DATA || chk == TextToSpeech.LANG_NOT_SUPPORTED) {
                                        tts?.setLanguage(Locale("ar"))
                                    }
                                } else {
                                    tts?.setLanguage(Locale("ar"))
                                }
                            } catch (_: Exception) {
                            }
                            val clean = text.replace(Regex("[\u2600-\u27BF\uD83C-\uDBFF\uDC00-\uDFFF]+"), "").trim()
                            if (clean.isNotEmpty()) {
                                tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, null, "bot_reply")
                            }
                        }
                        result.success(true)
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

                    "scanDevicePhotos" -> {
                        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            Manifest.permission.READ_MEDIA_IMAGES
                        } else {
                            Manifest.permission.READ_EXTERNAL_STORAGE
                        }
                        if (checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED) {
                            performPhotoScan(result)
                        } else {
                            pendingImgResult = result
                            requestPermissions(arrayOf(perm), imgPermReq)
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

    private class AssistantDrawingView(context: Context) : View(context) {
        private val paths = mutableListOf<Path>()
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.BLACK; style = Paint.Style.STROKE; strokeWidth = 7f
            strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
        }
        private var active: Path? = null
        init { setBackgroundColor(Color.WHITE) }
        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            paths.forEach { canvas.drawPath(it, paint) }
            active?.let { canvas.drawPath(it, paint) }
        }
        override fun onTouchEvent(event: android.view.MotionEvent): Boolean {
            when (event.action) {
                android.view.MotionEvent.ACTION_DOWN -> { active = Path().apply { moveTo(event.x, event.y) }; invalidate(); return true }
                android.view.MotionEvent.ACTION_MOVE -> { active?.lineTo(event.x, event.y); invalidate(); return true }
                android.view.MotionEvent.ACTION_UP -> { active?.let { paths.add(it) }; active = null; invalidate(); return true }
            }
            return true
        }
        fun clearDrawing() { paths.clear(); active = null; invalidate() }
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
