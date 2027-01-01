package com.example.home_lock_studio

import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.Toast

class AssistantQuickTileService : TileService() {

    companion object {
        const val PREFS_NAME = "robot_tile_prefs"
        const val KEY_SHAPE = "active_shape"
        const val KEY_NAME = "active_name"
        const val TILE_LABEL = "ユセフ"

        fun iconResForShape(shape: String?): Int {
            return when (shape?.lowercase()?.trim()) {
                "anime_boy" -> R.drawable.ic_tile_anime_boy
                "anime_girl" -> R.drawable.ic_tile_anime_girl
                "anime_couple" -> R.drawable.ic_tile_anime_couple
                "anime_girl_hands" -> R.drawable.ic_tile_anime_girl_hands
                "anime_girl_standing" -> R.drawable.ic_tile_anime_girl_standing
                else -> R.drawable.ic_assistant_quick_tile
            }
        }
    }

    private fun refreshTileUi(active: Boolean = RobotOverlayService.isRunning) {
        val tile = qsTile ?: return
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val shape = prefs.getString(KEY_SHAPE, "robot") ?: "robot"

        tile.label = TILE_LABEL
        tile.icon = Icon.createWithResource(this, iconResForShape(shape))
        tile.state = if (active) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = if (active) "شغال الآن" else "متوقف"
        }
        tile.updateTile()
    }

    override fun onTileAdded() {
        super.onTileAdded()
        refreshTileUi()
    }

    override fun onStartListening() {
        super.onStartListening()
        refreshTileUi()
    }

    override fun onClick() {
        super.onClick()

        // Toggle off if already running
        if (RobotOverlayService.isRunning) {
            val stopIntent = Intent(this, RobotOverlayService::class.java).apply {
                action = RobotOverlayService.ACTION_STOP
            }
            startService(stopIntent)
            refreshTileUi(active = false)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            Toast.makeText(this, "فعّل إذن الظهور فوق التطبيقات لتشغيل $TILE_LABEL", Toast.LENGTH_LONG).show()
            val settingsIntent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivityAndCollapse(settingsIntent)
            return
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val savedShape = prefs.getString(KEY_SHAPE, "anime_girl") ?: "anime_girl"
        val savedName = prefs.getString(KEY_NAME, TILE_LABEL) ?: TILE_LABEL

        val intent = Intent(this, RobotOverlayService::class.java).apply {
            action = RobotOverlayService.ACTION_START
            putExtra("shape", savedShape)
            putExtra("name", savedName)
            putExtra("roaming", true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
        refreshTileUi(active = true)
    }
}
