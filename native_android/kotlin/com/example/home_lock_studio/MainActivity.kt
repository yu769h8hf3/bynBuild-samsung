package com.example.home_lock_studio

import android.app.Activity
import android.app.WallpaperManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.OpenableColumns
import android.provider.Settings
import android.speech.RecognizerIntent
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

    private val samsungPackages = listOf(
        "com.samsung.android.goodlock",
        "yuh.yuh.finelock",
        "com.samsung.android.themedesigner",
        "com.samsung.systemui.lockstar",
        "com.samsung.android.app.clockface"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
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
                        result.success(
                            mapOf(
                                "isPlaying" to MusicLyricsService.isPlaying,
                                "positionMs" to MusicLyricsService.positionMs,
                                "durationMs" to MusicLyricsService.durationMs,
                                "title" to MusicLyricsService.currentTitle,
                                "currentLyric" to MusicLyricsService.currentLyric,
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
                            val ed = prefs.edit().putString("musicWidgetStyle", style).putFloat("musicBgDim", bgDim)
                            if (bgPath.isNullOrBlank()) ed.remove("musicBgImagePath") else ed.putString("musicBgImagePath", bgPath)
                            ed.apply()
                            val count = MusicWidgetProvider.updateAll(this)
                            result.success(count)
                        } catch (e: Exception) {
                            result.error("WIDGET_ERROR", e.localizedMessage ?: "تعذّر تحديث ويدجت الأغاني", null)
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

                    "startVoiceInput" -> {
                        try {
                            pendingVoiceResult = result
                            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-EG")
                                putExtra(RecognizerIntent.EXTRA_PROMPT, "اتكلم مع روبوت ستايل هوم...")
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
            val res = pendingVoiceResult
            pendingVoiceResult = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                res?.success(matches?.firstOrNull() ?: "")
            } else {
                res?.success(null)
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
                    runOnUiThread {
                        res?.success(mapOf("path" to dest.absolutePath, "title" to title))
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
}
