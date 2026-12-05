package com.example.personal_dashboard

import android.content.Intent
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var scan: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pd/scan").setMethodCallHandler { ruf, antwort ->
            if (ruf.method == "scanne") scanne(antwort) else antwort.notImplemented()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pd/anmeldung").setMethodCallHandler { ruf, antwort ->
            when (ruf.method) {
                "warte" -> AnmeldeDienst.starte(applicationContext)
                "fertig" -> {
                    // schließt das Browserfenster, das über der App liegt
                    startActivity(Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP))
                    AnmeldeDienst.stoppe(applicationContext)
                }
                else -> return@setMethodCallHandler antwort.notImplemented()
            }
            antwort.success(null)
        }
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

    /** Dokumentenscanner von Google: erkennt Ränder, entzerrt, mehrere Seiten. Die Kamera-Erlaubnis liegt bei ihm. */
    private fun scanne(antwort: MethodChannel.Result) {
        if (scan != null) return antwort.error("laeuft", "Der Scanner ist schon offen.", null)
        scan = antwort
        // auch ein Fehler schon beim Vorbereiten muss ankommen, sonst gilt der Scanner für immer als offen
        try {
            val einstellung = GmsDocumentScannerOptions.Builder()
                .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL)
                .setResultFormats(GmsDocumentScannerOptions.RESULT_FORMAT_JPEG)
                .setGalleryImportAllowed(true)
                .setPageLimit(10)
                .build()
            GmsDocumentScanning.getClient(einstellung).getStartScanIntent(this)
                .addOnSuccessListener {
                    try {
                        startIntentSenderForResult(it, SCAN, null, 0, 0, 0)
                    } catch (e: Exception) {
                        scanFehler(e)
                    }
                }
                .addOnFailureListener { scanFehler(it) }
        } catch (e: Exception) {
            scanFehler(e)
        }
    }

    private fun scanFehler(e: Exception) {
        scan?.error("scanner", "Der Scanner ließ sich nicht öffnen. Er braucht Google Play-Dienste. (${e.message})", null)
        scan = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SCAN) return super.onActivityResult(requestCode, resultCode, data)
        val antwort = scan ?: return
        scan = null
        try {
            val seiten = GmsDocumentScanningResult.fromActivityResultIntent(data)?.pages.orEmpty()
            antwort.success(seiten.map { s -> contentResolver.openInputStream(s.imageUri)!!.use { it.readBytes() } })
        } catch (e: Exception) {
            antwort.error("scanner", "Der Scan ließ sich nicht lesen. (${e.message})", null)
        }
    }

    private companion object {
        const val SCAN = 4711
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        TimerMitteilung.neueAktion = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
