package com.example.personal_dashboard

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
                "weg" -> antwort.success(TimerMitteilung.weg(c))
                "aktionen" -> antwort.success(TimerMitteilung.aktionen(c))
                "erledigt" -> antwort.success(TimerMitteilung.erledigt(c, ruf.arguments<List<String>>()!!))
                else -> antwort.notImplemented()
            }
        }
        TimerMitteilung.neueAktion = { kanal.invokeMethod("neu", null) }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        TimerMitteilung.neueAktion = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
