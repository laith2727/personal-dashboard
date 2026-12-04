package com.example.personal_dashboard

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import org.json.JSONArray

/**
 * Die laufende Zeiterfassung als Mitteilung mit großer Uhr und Knöpfen, auch auf dem Sperrbildschirm.
 * Die Knöpfe wirken sofort auf die Mitteilung und merken sich Aktion und Zeitpunkt; die App trägt beides
 * in die Daten ein, sobald sie läuft oder wieder geöffnet wird.
 */
object TimerMitteilung {
    private const val KENNUNG = 9999
    private const val KANAL = "zeituhr"
    private const val AKTION = "pd.timer"

    /** Gesetzt, solange die App läuft: dann übernimmt sie Aktionen sofort. */
    var neueAktion: (() -> Unit)? = null

    private fun merker(c: Context) = c.getSharedPreferences("pd_timer", Context.MODE_PRIVATE)

    /** [start] gilt beim Laufen, [dauer] beim Pausieren; beides in Millisekunden. */
    fun zeige(c: Context, id: String, titel: String, start: Long, dauer: Long, pause: Boolean) {
        merker(c).edit().putString("id", id).putString("titel", titel).putLong("start", start)
            .putLong("dauer", dauer).putBoolean("pause", pause).apply()
        val verwaltung = c.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            val kanal = NotificationChannel(KANAL, "Laufende Zeiterfassung", NotificationManager.IMPORTANCE_LOW)
            kanal.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            verwaltung.createNotificationChannel(kanal)
        }
        val verstrichen = if (pause) dauer else System.currentTimeMillis() - start
        fun ansicht(layout: Int) = RemoteViews(c.packageName, layout).apply {
            setChronometer(R.id.uhr, SystemClock.elapsedRealtime() - verstrichen, null, !pause)
            setTextViewText(R.id.titel, (if (pause) "Pausiert" else "Zeiterfassung läuft") + if (titel.isEmpty()) "" else " · $titel")
        }
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, KANAL) else Notification.Builder(c)
        val oeffnen = PendingIntent.getActivity(
            c, 0, Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE
        )
        b.setSmallIcon(R.mipmap.ic_launcher)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(ansicht(R.layout.timer_klein))
            .setCustomBigContentView(ansicht(R.layout.timer_gross))
            .setContentIntent(oeffnen)
            .setOngoing(!pause)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        fun knopf(nr: Int, was: String, name: String) {
            val an = PendingIntent.getBroadcast(
                c, nr, Intent(c, TimerEmpfaenger::class.java).setAction(AKTION).putExtra("was", was).putExtra("id", id),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            @Suppress("DEPRECATION")
            b.addAction(Notification.Action.Builder(0, name, an).build())
        }
        if (pause) knopf(1, "weiter", "Fortsetzen") else knopf(2, "pause", "Pause")
        // „Stopp“ führt in die App; ein Empfänger darf sie seit Android 12 nicht selbst öffnen
        val app = c.packageManager.getLaunchIntentForPackage(c.packageName)!!
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .putExtra("was", "stopp").putExtra("id", id)
        val stopp = PendingIntent.getActivity(c, 3, app, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        @Suppress("DEPRECATION")
        b.addAction(Notification.Action.Builder(0, "Stopp", stopp).build())
        try {
            verwaltung.notify(KENNUNG, b.build())
        } catch (_: SecurityException) {
        } // ohne Erlaubnis für Mitteilungen bleibt die Uhr in der App
    }

    fun weg(c: Context) {
        merker(c).edit().remove("id").apply()
        c.getSystemService(NotificationManager::class.java).cancel(KENNUNG)
    }

    fun gedrueckt(c: Context, was: String, id: String) {
        val m = merker(c)
        if (m.getString("id", null) != id) return // veralteter Aufruf, etwa aus der App-Übersicht
        val jetzt = System.currentTimeMillis()
        val liste = JSONArray(m.getString("aktionen", "[]")).put("$was|$id|$jetzt")
        m.edit().putString("aktionen", liste.toString()).apply()
        val titel = m.getString("titel", "") ?: ""
        val start = m.getLong("start", jetzt)
        val dauer = m.getLong("dauer", 0)
        val pause = m.getBoolean("pause", false)
        when {
            was == "stopp" -> weg(c)
            was == "pause" && !pause -> zeige(c, id, titel, start, jetzt - start, true)
            was == "weiter" && pause -> zeige(c, id, titel, jetzt - dauer, 0, false)
        }
        neueAktion?.invoke()
    }

    fun aktionen(c: Context): List<String> {
        val a = JSONArray(merker(c).getString("aktionen", "[]"))
        return (0 until a.length()).map { a.getString(it) }
    }

    fun erledigt(c: Context, welche: List<String>) {
        val rest = JSONArray(aktionen(c).filterNot { it in welche })
        merker(c).edit().putString("aktionen", rest.toString()).apply()
    }
}

class TimerEmpfaenger : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        TimerMitteilung.gedrueckt(context, intent.getStringExtra("was") ?: return, intent.getStringExtra("id") ?: return)
    }
}
