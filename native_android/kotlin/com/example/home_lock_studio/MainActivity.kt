package com.example.home_lock_studio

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
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.home_lock_studio/native"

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

                    "updateWidget" -> {
                        try {
                            val prefs = getSharedPreferences("studio_widget_prefs", Context.MODE_PRIVATE)
                            val editor = prefs.edit()
                            editor.putString("title", call.argument<String>("title") ?: "ستايل هوم")
                            editor.putString("subtitle", call.argument<String>("subtitle") ?: "يومك سعيد")
                            editor.putString("logo", call.argument<String>("logo") ?: "✦")
                            editor.putString("style", call.argument<String>("style") ?: "dark")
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
