package com.example.personal_dashboard

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Hält die App wach, während die Google-Anmeldung im Browser davor liegt. Sonst friert Android sie ein,
 * sie nimmt die Rückkehr nicht an und die Browserseite lädt endlos.
 * shortcut: Android gibt dafür etwa drei Minuten; wer länger braucht, wechselt wie früher selbst zurück.
 */
class AnmeldeDienst : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val bau = if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(NotificationChannel("anmeldung", "Anmeldung", NotificationManager.IMPORTANCE_LOW))
            Notification.Builder(this, "anmeldung")
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        val mitteilung = bau.setSmallIcon(applicationInfo.icon).setContentTitle("Google-Anmeldung läuft").build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(ID, mitteilung, ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE)
        } else {
            startForeground(ID, mitteilung)
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int) = stopSelf()

    companion object {
        private const val ID = 4712

        fun starte(c: Context) {
            val i = Intent(c, AnmeldeDienst::class.java)
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
        }

        fun stoppe(c: Context) {
            c.stopService(Intent(c, AnmeldeDienst::class.java))
        }
    }
}
