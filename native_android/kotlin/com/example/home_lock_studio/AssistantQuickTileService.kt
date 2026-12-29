package com.example.home_lock_studio

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.Toast

class AssistantQuickTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        qsTile?.state = if (RobotOverlayService.isRunning) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        qsTile?.updateTile()
    }

    override fun onClick() {
        super.onClick()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            Toast.makeText(this, "فعّل إذن الظهور فوق التطبيقات لتشغيل المساعد العائم", Toast.LENGTH_LONG).show()
            val settingsIntent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivityAndCollapse(settingsIntent)
            return
        }

        val intent = Intent(this, RobotOverlayService::class.java).apply {
            action = RobotOverlayService.ACTION_START
            putExtra("shape", "anime_girl")
            putExtra("name", "المساعد")
            putExtra("roaming", true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(intent) else startService(intent)
        qsTile?.state = Tile.STATE_ACTIVE
        qsTile?.updateTile()
    }
}
