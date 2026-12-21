package com.example.chameo

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        /** Ktorú stránku otvoriť (posiela ju dlaždica v rýchlych nastaveniach). */
        const val EXTRA_PAGE = "com.example.chameo.PAGE"

        /** Dlhší text nemá zmysel – heslá a zašifrované reťazce sú krátke. */
        private const val MAX_SHARED_LENGTH = 10_000
    }

    private var channel: MethodChannel? = null

    /** Zdieľaný text alebo stránka, ktorú si Dart ešte nevyzdvihol. */
    private var pending: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Zakáže snímky obrazovky a náhľad appky v zozname posledných aplikácií.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
        if (savedInstanceState == null) pending = incomingFrom(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val incoming = incomingFrom(intent) ?: return
        val ch = channel
        if (ch != null) ch.invokeMethod("incoming", incoming) else pending = incoming
    }

    /** Zdieľanie textu (Zdieľať → Chameo) alebo dlaždica s generátorom. */
    private fun incomingFrom(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        val result = mutableMapOf<String, String>()
        if (intent.action == Intent.ACTION_SEND && intent.type?.startsWith("text/") == true) {
            val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            if (!text.isNullOrBlank() && text.length <= MAX_SHARED_LENGTH) result["text"] = text
        }
        if (intent.getStringExtra(EXTRA_PAGE) == "generator") result["page"] = "generator"
        return result.ifEmpty { null }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "chameo/platform")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            when (call.method) {
                "copySensitive" -> {
                    val clip = ClipData.newPlainText("", call.argument<String>("text") ?: "")
                    // Android 13+: text sa neukáže v náhľade schránky a klávesnice
                    // (napr. Gboard) ho neuložia do histórie schránky.
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        clip.description.extras = PersistableBundle().apply {
                            putBoolean("android.content.extra.IS_SENSITIVE", true)
                        }
                    }
                    clipboard.setPrimaryClip(clip)
                    result.success(null)
                }
                // Súkromný priečinok appky – tu sa ukladajú len nastavenia.
                "filesDir" -> result.success(filesDir.absolutePath)
                // Aktualizácia: otvorí odkaz na APK (alebo Obtainium) v prehliadači.
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url == null || !url.startsWith("https://")) {
                        result.error("bad_url", "Neplatný odkaz", null)
                    } else {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(null)
                    }
                }
                "clear" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        clipboard.clearPrimaryClip()
                    } else {
                        clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
                    }
                    result.success(null)
                }
                // Dart si vyzdvihne zdieľaný text, s ktorým sa appka spustila.
                "takeIncoming" -> {
                    result.success(pending)
                    pending = null
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
