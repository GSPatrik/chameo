package com.example.chameo

import android.annotation.TargetApi
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * Dlaždica „Chameo generátor“ v rýchlych nastaveniach (Android 7+).
 * Ťuknutie otvorí Chameo rovno na generátore hesiel. Sama nič negeneruje
 * ani nekopíruje – heslo vznikne až v appke.
 */
@TargetApi(Build.VERSION_CODES.N)
class GeneratorTileService : TileService() {

    override fun onStartListening() {
        super.onStartListening()
        qsTile?.let {
            it.state = Tile.STATE_INACTIVE
            it.updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        val intent = Intent(this, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_PAGE, "generator")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val open = Runnable {
            if (Build.VERSION.SDK_INT >= 34) {
                // Android 14+ prijme len PendingIntent.
                val pending = PendingIntent.getActivity(
                    this,
                    0,
                    intent,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
                startActivityAndCollapse(pending)
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(intent)
            }
        }
        // Na zamknutej obrazovke najprv odomknúť – heslá nepatria na zámok.
        if (isLocked) unlockAndRun(open) else open.run()
    }
}
