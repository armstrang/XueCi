package com.armstrang.xueci

import android.Manifest
import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.webkit.WebViewAssetLoader
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

/**
 * The Flutter app's Android side: method channel "xueci/native" — speech ([SpeechEngine]),
 * speaking recognition ([Listen]), disposable BCT recording ([TalkRecording]), daily reminder,
 * sharing, home-screen widgets, donations ([Donate]), plus one-time v1.x progress migration.
 */
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    @Volatile private var ready = false
    private var startedAt = 0L
    private var legacyView: WebView? = null
    private val main = Handler(Looper.getMainLooper())
    private val widgetIo = Executors.newSingleThreadExecutor()
    private var donate: Donate? = null
    private var listenResult: MethodChannel.Result? = null
    private var micResult: MethodChannel.Result? = null
    private var talkMicResult: MethodChannel.Result? = null
    private var widgetWord: String? = null
    private var listenLimit = Listen.LIMIT_MS
    private var listenConversation = false
    private var listenHotwords: List<String> = emptyList()
    private var preferredVoicePref: String? = null

    private val speech: SpeechEngine by lazy {
        SpeechEngine(
            context = this,
            onState = { st -> if (!useNeuralTts()) invokeUi("ttsReady", st) },
            onEvent = { ev -> invokeUi("ttsEv", ev) },
            onLegacyDone = { invokeUi("ttsDone", null) },
        )
    }

    private val neuralTts: NeuralTts by lazy {
        NeuralTts(
            context = applicationContext,
            onEvent = { ev -> invokeUi("ttsEv", ev) },
            onLegacyDone = { invokeUi("ttsDone", null) },
        )
    }

    private val neuralAsr: NeuralAsr by lazy {
        NeuralAsr(applicationContext) { ev -> invokeUi("listenEv", ev) }
    }

    private val uiSound: UiSound by lazy {
        UiSound(applicationContext)
    }

    private val talkRecording: TalkRecording by lazy {
        TalkRecording(
            context = applicationContext,
            onEvent = { ev -> invokeUi("talkRecEv", ev) },
            onDone = { invokeUi("talkAudioDone", null) },
        )
    }

    private val listener: Listen by lazy {
        Listen(this) { ev -> invokeUi("listenEv", ev) }
    }

    private fun useNeuralTts(): Boolean =
        neuralTts.isBundled() && NeuralTts.isNeuralPref(preferredVoicePref)

    private fun combinedVoicesJson(): String {
        val out = neuralTts.presetsJson(preferredVoicePref)
        val sys = runCatching { JSONArray(speech.voicesJson()) }.getOrNull()
        if (sys != null) {
            for (i in 0 until sys.length()) out.put(sys.get(i))
        }
        return out.toString()
    }

    private fun startListeningNow(done: (String?) -> Unit) {
        if (neuralAsr.isBundled()) {
            neuralAsr.startLive(listenLimit, listenConversation, listenHotwords) { ans ->
                if (ans == "!") {
                    listener.start(listenLimit, listenConversation) { fallback -> main.post { done(fallback) } }
                } else {
                    main.post { done(ans) }
                }
            }
        } else {
            listener.start(listenLimit, listenConversation) { ans -> main.post { done(ans) } }
        }
    }

    private fun invokeUi(method: String, arg: Any?) {
        main.post {
            if (::channel.isInitialized && !isDestroyed) {
                runCatching { channel.invokeMethod(method, arg) }
            }
        }
    }

    private fun don(): Donate = donate ?: Donate(this).also { donate = it }

    /** Request the highest supported display refresh rate (90/120 Hz) at the native resolution unless Battery Saver is active. */
    private fun enableHighRefreshRate() {
        runCatching {
            val pm = getSystemService(POWER_SERVICE) as? PowerManager
            if (pm?.isPowerSaveMode == true) return
            val disp = if (Build.VERSION.SDK_INT >= 30) display else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            }
            if (disp == null) return
            val cur = disp.mode ?: return
            val best = disp.supportedModes
                .filter { it.physicalWidth == cur.physicalWidth && it.physicalHeight == cur.physicalHeight }
                .maxByOrNull { it.refreshRate } ?: return
            if (best.modeId != cur.modeId && best.refreshRate > cur.refreshRate + 1f) {
                val lp = window.attributes
                lp.preferredDisplayModeId = best.modeId
                window.attributes = lp
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        startedAt = SystemClock.uptimeMillis()
        installSplashScreen().apply {
            setKeepOnScreenCondition { !ready && SystemClock.uptimeMillis() - startedAt < 2500 }
            setOnExitAnimationListener { v ->
                v.view.animate().alpha(0f).setDuration(150).withEndAction { v.remove() }.start()
            }
        }
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        volumeControlStream = AudioManager.STREAM_MUSIC
        widgetWord = intent?.getStringExtra(XueciWordWidget.EXTRA_WORD)
        TalkRecording.cleanupStaleCache(applicationContext)
        listener.recover()
        if (!neuralAsr.isBundled()) listener.probeOnDeviceSupport()
        speech.start()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "xueci/native")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "filesDir" -> result.success(filesDir.absolutePath)
                "legacy" -> readLegacy { result.success(it) }
                "ready" -> {
                    ready = true
                    uiSound.warmUp()
                    if (neuralTts.isBundled()) {
                        invokeUi("ttsReady", "ready")
                        neuralTts.warmUp()
                    }
                    if (neuralAsr.isBundled()) {
                        neuralAsr.extractPackOnly()
                    }
                    result.success(null)
                }
                "ttsStatus" -> {
                    val force = call.arguments == true
                    if (useNeuralTts()) {
                        result.success("ready")
                    } else {
                        if (force || speech.state != "ready") speech.refresh(forceRebind = force)
                        result.success(speech.state)
                    }
                }
                "ttsVoices" -> result.success(combinedVoicesJson())
                "ttsSetVoice" -> {
                    val pref = (call.arguments as? String)?.takeIf { it.isNotBlank() }
                    preferredVoicePref = pref
                    if (NeuralTts.isNeuralPref(pref)) {
                        neuralTts.setPreset(pref)
                        if (neuralTts.isBundled()) invokeUi("ttsReady", "ready")
                    } else {
                        speech.setPreferredVoice(if (pref == NeuralTts.SYSTEM_VOICE_ID) null else pref)
                        speech.refresh()
                        invokeUi("ttsReady", speech.state)
                    }
                    result.success(null)
                }
                "speak" -> {
                    val text = call.argument<String>("text") ?: ""
                    val rate = (call.argument<Double>("rate") ?: 0.9).toFloat()
                    listener.unmuteNow()
                    talkRecording.pause()
                    if (useNeuralTts()) {
                        speech.stop(notify = false)
                        neuralTts.speak(text, rate)
                    } else {
                        neuralTts.stop(notify = false)
                        speech.speak(text, rate)
                    }
                    result.success(null)
                }
                "speakSegments" -> {
                    val raw = call.argument<List<*>>("segments") ?: emptyList<Any>()
                    val segments = raw.mapNotNull { it as? String }
                    val rate = (call.argument<Double>("rate") ?: 0.9).toFloat()
                    val pauseMs = (call.argument<Number>("pauseMs")?.toLong() ?: 280L).coerceIn(0L, 1200L)
                    listener.unmuteNow()
                    talkRecording.pause()
                    if (useNeuralTts()) {
                        speech.stop(notify = false)
                        neuralTts.speakSegments(segments, rate, pauseMs)
                    } else {
                        neuralTts.stop(notify = false)
                        speech.speakSegments(segments, rate, pauseMs)
                    }
                    result.success(null)
                }
                "ttsPrefetch" -> {
                    val raw = call.argument<List<*>>("texts") ?: emptyList<Any>()
                    val texts = raw.mapNotNull { it as? String }
                    val rate = (call.argument<Double>("rate") ?: 0.9).toFloat()
                    if (useNeuralTts()) neuralTts.prefetch(texts, rate)
                    result.success(null)
                }
                "playSfx" -> {
                    val kind = call.arguments as? String ?: ""
                    if (kind.isNotEmpty()) uiSound.play(kind)
                    result.success(null)
                }
                "stopSpeaking" -> {
                    neuralTts.stop()
                    speech.stop()
                    result.success(null)
                }
                "openTtsSettings" -> result.success(openTtsSettings())
                "setReminder" -> {
                    val o = JSONObject(call.arguments as String)
                    Reminder.save(
                        applicationContext, o.optBoolean("on"), o.optInt("h", 19), o.optInt("m", 0),
                        o.optString("title"), o.optString("body"), o.optString("channel"),
                    )
                    result.success(null)
                }
                "markStudied" -> { Reminder.markStudied(applicationContext); result.success(null) }
                "setRestDays" -> {
                    val a = JSONArray(call.arguments as String)
                    Reminder.setRestDays(applicationContext, (0 until a.length()).joinToString(",") { a.optInt(it).toString() })
                    result.success(null)
                }
                "notifStatus" -> result.success(if (notificationsAllowed()) "granted" else "off")
                "requestNotifications" -> { requestNotifications(); result.success(null) }
                "openNotifSettings" -> { openNotificationSettings(); result.success(null) }
                "canRemind" -> result.success(true)
                "shareText" -> result.success(shareText(call.arguments as String))
                "shareImage" -> result.success(shareImage(call.argument<ByteArray>("png"), call.argument<String>("text") ?: ""))
                "openUrl" -> { openUrl(call.arguments as String); result.success(null) }
                "setWidget" -> { XueciWidget.save(applicationContext, call.arguments as String); result.success(null) }
                "setWords" -> {
                    val data = call.arguments as String
                    widgetIo.execute { XueciWordWidget.save(applicationContext, data) }
                    result.success(null)
                }
                "takeWord" -> { result.success(widgetWord); widgetWord = null }
                "donProducts" -> {
                    val a = JSONArray(call.arguments as String)
                    don().products((0 until a.length()).map { a.getString(it) }) { main.post { result.success(it) } }
                }
                "donBuy" -> don().buy(call.arguments as String) { main.post { result.success(it) } }
                "canListen" -> result.success(neuralAsr.isBundled() || canListen() || listener.available())
                "micGranted" -> result.success(micGranted())
                "listenStart" -> {
                    val args = call.arguments as? Map<*, *>
                    listenLimit = ((args?.get("limitMs") ?: call.arguments) as? Number)?.toLong() ?: Listen.LIMIT_MS
                    listenConversation = args?.get("conversation") == true
                    listenHotwords = (args?.get("hotwords") as? List<*>)?.mapNotNull { it as? String } ?: emptyList()
                    // Stop any active TTS or BCT recording before opening the speech recognizer.
                    neuralTts.stop()
                    speech.stop()
                    talkRecording.stop()
                    talkRecording.pause()
                    if (micGranted()) {
                        startListeningNow { result.success(it) }
                    } else {
                        micResult?.success("denied")
                        micResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), REQ_MIC)
                    }
                }
                "talkAudioSupported" -> {
                    if (neuralAsr.isBundled()) {
                        result.success(true)
                    } else {
                        listener.probeOnDeviceSupport { ok -> result.success(ok) }
                    }
                }
                "talkDownloadOnDevice" -> result.success(listener.triggerOnDeviceDownload())
                "talkRecord" -> {
                    if (micGranted()) recordTalk(result)
                    else if (talkMicResult == null) {
                        talkMicResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), REQ_TALK_MIC)
                    } else result.success(null)
                }
                "talkRecordStop" -> { talkRecording.stop(); result.success(null) }
                "talkAudioPlay" -> {
                    listener.unmuteNow()
                    neuralTts.stop()
                    speech.stop()
                    talkRecording.play { ok -> main.post { result.success(ok) } }
                }
                "talkAudioPause" -> { talkRecording.pause(); result.success(null) }
                "talkAudioSeek" -> { talkRecording.seek((call.arguments as? Number)?.toInt() ?: 0); result.success(null) }
                "talkAudioPosition" -> result.success(talkRecording.position())
                "talkAudioClear" -> { clearTalkAudio(); result.success(null) }
                "talkAudioSend" -> {
                    talkRecording.pause()
                    val args = call.arguments as? Map<*, *>
                    val recMs = ((args?.get("recordedMs") ?: call.arguments) as? Number)?.toLong() ?: 30_000L
                    val hotwords = (args?.get("hotwords") as? List<*>)?.mapNotNull { it as? String } ?: emptyList()
                    talkRecording.rawAsync { audio ->
                        if (audio == null) {
                            main.post { result.success(null) }
                        } else if (neuralAsr.isBundled()) {
                            neuralAsr.transcribePcmFile(audio, hotwords) { ans ->
                                main.post { result.success(ans) }
                            }
                        } else {
                            val timeout = (recMs * 2L + 15_000L).coerceIn(30_000L, 90_000L)
                            listener.start(timeout, conversation = true, audio = audio) { ans ->
                                main.post { result.success(ans) }
                            }
                        }
                    }
                }
                "listenStop" -> {
                    neuralAsr.stopLive()
                    listener.stop()
                    result.success(null)
                }
                "openAppSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    } catch (_: ActivityNotFoundException) {
                    }
                    result.success(null)
                }
                "listen" -> listen(call.arguments as? String ?: "", result)
                else -> result.notImplemented()
            }
        }
    }

    // ---------------------------------------------------------------- speaking practice
    private fun recordTalk(result: MethodChannel.Result) {
        neuralTts.stop()
        speech.stop()
        neuralAsr.cancelLive()
        listener.end()
        listener.unmuteNow()
        talkRecording.start { out -> main.post { result.success(out) } }
    }

    private fun clearTalkAudio() {
        talkMicResult?.success(null)
        talkMicResult = null
        talkRecording.clear()
        neuralAsr.cancelFileTranscription()
        listener.cancelRecordingTranscription()
    }

    private fun recognizeIntent(prompt: String) = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "zh-CN")
        putExtra("android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES", arrayOf("zh-CN"))
        putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
        if (prompt.isNotEmpty()) putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
    }

    private fun micGranted(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun canListen(): Boolean =
        recognizeIntent("").resolveActivity(packageManager) != null

    private fun listen(prompt: String, result: MethodChannel.Result) {
        listenResult?.success(null)
        listenResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(recognizeIntent(prompt), REQ_LISTEN)
        } catch (e: ActivityNotFoundException) {
            listenResult = null
            result.success("!")
        }
    }

    @Deprecated("startActivityForResult is enough here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_LISTEN) return
        val r = listenResult ?: return
        listenResult = null
        if (resultCode != RESULT_OK) {
            r.success(null)
            return
        }
        val heard = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS) ?: arrayListOf()
        r.success(JSONArray(heard).toString())
    }

    // ---------------------------------------------------------------- v1.x progress
    @SuppressLint("SetJavaScriptEnabled")
    private fun readLegacy(done: (String?) -> Unit) {
        val data = File(applicationInfo.dataDir, "app_webview")
        if (!data.isDirectory) {
            done(null)
            return
        }
        var answered = false
        fun answer(s: String?) {
            main.post {
                if (answered) return@post
                answered = true
                done(s)
                legacyView?.destroy()
                legacyView = null
            }
        }
        try {
            val host = "appassets.androidplatform.net"
            val loader = WebViewAssetLoader.Builder()
                .setDomain(host)
                .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(this))
                .build()
            val w = WebView(this)
            legacyView = w
            w.settings.javaScriptEnabled = true
            w.settings.domStorageEnabled = true
            w.settings.allowFileAccess = false
            w.settings.allowContentAccess = false
            w.addJavascriptInterface(object {
                @JavascriptInterface
                fun done(json: String) = answer(json)
            }, "XcLegacy")
            w.webViewClient = object : WebViewClient() {
                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                    loader.shouldInterceptRequest(request.url)

                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true
            }
            w.loadUrl("https://$host/assets/legacy.html")
            main.postDelayed({ answer("!") }, 8000)
        } catch (e: Exception) {
            answer("!")
        }
    }

    private fun openTtsSettings(): Boolean {
        val intents = listOf(
            Intent("com.android.settings.TTS_SETTINGS").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (i in intents) {
            try {
                startActivity(i)
                return true
            } catch (_: ActivityNotFoundException) {
            }
        }
        return false
    }

    // ---------------------------------------------------------------- notifications
    private fun notificationsAllowed(): Boolean {
        val permitted = Build.VERSION.SDK_INT < 33 ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        return permitted && NotificationManagerCompat.from(this).areNotificationsEnabled()
    }

    private fun notifResult(allowed: Boolean) = invokeUi("notifResult", allowed)

    private fun requestNotifications() {
        if (notificationsAllowed()) {
            notifResult(true)
        } else if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIF_REQUEST)
        } else {
            openNotificationSettings()
            notifResult(false)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIF_REQUEST) notifResult(notificationsAllowed())
        if (requestCode == REQ_TALK_MIC) {
            val pending = talkMicResult ?: return
            talkMicResult = null
            if (micGranted()) recordTalk(pending) else pending.success(mapOf("denied" to true))
        }
        if (requestCode == REQ_MIC) {
            val r = micResult ?: return
            micResult = null
            if (micGranted()) startListeningNow { r.success(it) } else r.success("denied")
        }
    }

    private fun openNotificationSettings() {
        val i = if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        }
        try {
            startActivity(i)
        } catch (_: ActivityNotFoundException) {
        }
    }

    // ---------------------------------------------------------------- sharing and links
    private fun shareText(text: String): Boolean {
        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
        return try {
            startActivity(Intent.createChooser(send, null))
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun shareImage(png: ByteArray?, text: String): Boolean {
        if (png == null) return false
        return try {
            val dir = File(cacheDir, "share")
            if (!dir.isDirectory && !dir.mkdirs()) return false
            val f = File(dir, "xueci-card.png")
            f.writeBytes(png)
            val uri = FileProvider.getUriForFile(this, "$packageName.files", f)
            val send = Intent(Intent.ACTION_SEND)
                .setType("image/png")
                .putExtra(Intent.EXTRA_STREAM, uri)
                .putExtra(Intent.EXTRA_TEXT, text)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            send.clipData = ClipData.newRawUri("", uri)
            startActivity(Intent.createChooser(send, null))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openUrl(url: String) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        } catch (_: ActivityNotFoundException) {
        }
    }

    // ---------------------------------------------------------------- life cycle
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val w = intent.getStringExtra(XueciWordWidget.EXTRA_WORD) ?: return
        if (::channel.isInitialized) invokeUi("openWord", w) else widgetWord = w
    }

    override fun onResume() {
        super.onResume()
        Reminder.schedule(this)
        if (!useNeuralTts()) speech.refresh()
        if (!neuralAsr.isBundled()) listener.probeOnDeviceSupport()
    }

    override fun onPause() {
        neuralTts.stop()
        speech.stop()
        neuralAsr.cancelLive()
        listener.end()
        talkRecording.stop()
        talkRecording.pause()
        super.onPause()
    }

    override fun onDestroy() {
        main.removeCallbacksAndMessages(null)
        widgetIo.shutdownNow()
        talkRecording.release()
        neuralAsr.release()
        listener.release()
        neuralTts.release()
        uiSound.release()
        speech.release()
        legacyView?.destroy()
        legacyView = null
        donate?.end()
        donate = null
        super.onDestroy()
    }

    companion object {
        private const val REQ_LISTEN = 7301
        private const val REQ_MIC = 7302
        private const val REQ_TALK_MIC = 7303
        private const val NOTIF_REQUEST = 7
    }
}
