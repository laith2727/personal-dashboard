package com.example.personal_dashboard

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val kanal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pd/timer")
        val c = applicationContext
        kanal.setMethodCallHandler { ruf, antwort ->
            when (ruf.method) {
                "zeige" -> {
                    TimerMitteilung.zeige(
                        c, ruf.argument<String>("id")!!, ruf.argument<String>("titel")!!,
                        ruf.argument<Number>("start")!!.toLong(), ruf.argument<Number>("dauer")!!.toLong(),
                        ruf.argument<Boolean>("pause")!!
                    )
                    antwort.success(null)
                }
                "weg" -> {
                    TimerMitteilung.weg(c)
                    antwort.success(null) // Unit kann der Kanal nicht übertragen
                }
                "aktionen" -> antwort.success(TimerMitteilung.aktionen(c))
                "erledigt" -> {
                    TimerMitteilung.erledigt(c, ruf.arguments<List<String>>()!!)
                    antwort.success(null)
                }
                else -> antwort.notImplemented()
            }
        }
        TimerMitteilung.neueAktion = { kanal.invokeMethod("neu", null) }
        knopfAus(intent) // Start durch „Stopp“, als die App noch nicht lief
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        knopfAus(intent)
    }

    /** Ein Knopf, der die App öffnet, bringt Aktion und Zeit im Aufruf mit; sie gilt nur einmal. */
    private fun knopfAus(i: Intent?) {
        val was = i?.getStringExtra("was") ?: return
        val id = i.getStringExtra("id") ?: return
        i.removeExtra("was")
        TimerMitteilung.gedrueckt(applicationContext, was, id)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        TimerMitteilung.neueAktion = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
