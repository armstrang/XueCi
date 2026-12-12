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
import android.view.MotionEvent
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
import com.google.android.play.core.review.ReviewManagerFactory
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
    private var pendingBackupBytes: ByteArray? = null
    private var listenLimit = Listen.LIMIT_MS
    private var listenConversation = false
    private var listenHotwords: List<String> = emptyList()

    private val backupFile: BackupFile by lazy { BackupFile(this) }
    private val driveSync: DriveSync by lazy { DriveSync(this) }

    private fun handleBackupViewIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        widgetIo.execute {
            val bytes = BackupFile.readUri(applicationContext, uri) ?: return@execute
            main.post {
                if (::channel.isInitialized && !isDestroyed) {
                    invokeUi("openBackupFile", bytes)
                } else {
                    pendingBackupBytes = bytes
                }
            }
        }
    }

    private val speech: SpeechEngine by lazy {
        SpeechEngine(
            context = this,
            onState = { st -> invokeUi("ttsReady", st) },
            onEvent = { ev -> invokeUi("ttsEv", ev) },
            onLegacyDone = { invokeUi("ttsDone", null) },
        )
    }

    private val asrPack: AsrPack by lazy { AsrPack(applicationContext) }
    private val artPack: ArtPack by lazy { ArtPack(applicationContext) }

    /** v2.1: the chapter dialogue voices (Play pack voice_pack, or the APK's own assets) */
    private val voicePack: VoicePack by lazy { VoicePack(applicationContext) }
    private var voiceUsed = false

    private val neuralAsr: NeuralAsr by lazy {
        NeuralAsr(applicationContext, asrPack) { ev -> invokeUi("listenEv", ev) }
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

    private val ownVoice: OwnVoice by lazy { OwnVoice(applicationContext) }
    private var ownUsed = false

    private val listener: Listen by lazy {
        Listen(this) { ev -> invokeUi("listenEv", ev) }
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

    // v2.0.7: the high refresh rate (90/120 Hz) is asked for only while the learner touches the screen and for a
    // moment after (flings, springs, page moves), and for the opening; on a still screen the system picks the rate
    // again, which saves battery on phones that would otherwise keep the panel at its highest rate. Battery Saver:
    // never asked for.
    private var hiModeId = 0 // the display mode asked for now (0 = the system's choice)
    private var bestModeId = -1 // the fastest mode at the current resolution, -1 = not looked up yet
    private val calmRefresh = Runnable { askDisplayMode(0) }

    private fun askDisplayMode(id: Int) {
        runCatching {
            val lp = window.attributes
            if (lp.preferredDisplayModeId != id) {
                lp.preferredDisplayModeId = id
                window.attributes = lp
            }
            hiModeId = id
        }
    }

    /** the fastest display mode at the native resolution, or 0 when the panel has nothing above 60 Hz */
    private fun fastestMode(): Int = runCatching {
        val disp = (if (Build.VERSION.SDK_INT >= 30) display else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }) ?: return@runCatching 0
        val cur = disp.mode ?: return@runCatching 0
        val best = disp.supportedModes
            .filter { it.physicalWidth == cur.physicalWidth && it.physicalHeight == cur.physicalHeight }
            .maxByOrNull { it.refreshRate }
        if (best != null && best.refreshRate > 61f) best.modeId else 0
    }.getOrDefault(0)

    /** Asks for the high refresh rate for [holdMs] from now (each call extends it). */
    private fun boostRefresh(holdMs: Long) {
        main.removeCallbacks(calmRefresh)
        val pm = getSystemService(POWER_SERVICE) as? PowerManager
        if (pm?.isPowerSaveMode == true) {
            if (hiModeId != 0) askDisplayMode(0)
            return
        }
        if (bestModeId < 0) bestModeId = fastestMode()
        if (bestModeId == 0) return
        if (hiModeId != bestModeId) askDisplayMode(bestModeId)
        main.postDelayed(calmRefresh, holdMs)
    }

    override fun dispatchTouchEvent(ev: MotionEvent?): Boolean {
        boostRefresh(REFRESH_HOLD_TOUCH_MS)
        return super.dispatchTouchEvent(ev)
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
        boostRefresh(REFRESH_HOLD_OPEN_MS)
        volumeControlStream = AudioManager.STREAM_MUSIC
        widgetWord = intent?.getStringExtra(XueciWordWidget.EXTRA_WORD)
        handleBackupViewIntent(intent)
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
                "haptic" -> {
                    val w = call.argument<String>("w") ?: "tap"
                    val sc = (call.argument<Double>("s") ?: 1.0).toFloat()
                    Haptics.play(applicationContext, w, sc)
                    result.success(null)
                }
                "refreshWidgets" -> {
                    XueciWidget.update(applicationContext)
                    result.success(null)
                }
                "legacy" -> readLegacy { result.success(it) }
                // Google Play's in-app review sheet. Play decides whether it shows (quota, not from Play):
                // the answer only says the flow ended, never what the person did, so nothing is rewarded or filtered.
                "askReview" -> {
                    try {
                        val rm = ReviewManagerFactory.create(applicationContext)
                        rm.requestReviewFlow().addOnCompleteListener { req ->
                            if (!req.isSuccessful || isFinishing) {
                                result.success(false)
                            } else {
                                rm.launchReviewFlow(this, req.result).addOnCompleteListener { result.success(true) }
                            }
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "ready" -> {
                    ready = true
                    uiSound.warmUp()
                    if (speech.state != "init") invokeUi("ttsReady", speech.state)
                    // The speech model loads only when a speaking screen opens ("asrPrepare"), never here.
                    // v2.0.6: delete the copy older versions unpacked (~73 MB) and the retired TTS pack (~31 MB).
                    widgetIo.execute { AsrPack.cleanOldCopy(applicationContext) }
                    result.success(null)
                }
                "ttsStatus" -> {
                    val force = call.arguments == true
                    if (force || speech.state != "ready") speech.refresh(forceRebind = force)
                    result.success(speech.state)
                }
                "ttsVoices" -> result.success(speech.voicesJson())
                "ttsSetVoice" -> {
                    val pref = (call.arguments as? String)?.takeIf { it.isNotBlank() }
                    speech.setPreferredVoice(pref)
                    speech.refresh()
                    invokeUi("ttsReady", speech.state)
                    result.success(null)
                }
                "speak" -> {
                    val text = call.argument<String>("text") ?: ""
                    val rate = (call.argument<Double>("rate") ?: 0.9).toFloat()
                    val pitch = (call.argument<Number>("pitch")?.toFloat() ?: 1.0f)
                    listener.unmuteNow()
                    talkRecording.pause()
                    if (voiceUsed) voicePack.stop()
                    speech.speak(text, rate, pitch, call.argument<String>("id"))
                    result.success(null)
                }
                "speakSegments" -> {
                    val raw = call.argument<List<*>>("segments") ?: emptyList<Any>()
                    val segments = raw.mapNotNull { it as? String }
                    val rate = (call.argument<Double>("rate") ?: 0.9).toFloat()
                    val pauseMs = (call.argument<Number>("pauseMs")?.toLong() ?: 280L).coerceIn(0L, 1200L)
                    val pitch = (call.argument<Number>("pitch")?.toFloat() ?: 1.0f)
                    listener.unmuteNow()
                    talkRecording.pause()
                    if (voiceUsed) voicePack.stop()
                    speech.speakSegments(segments, rate, pauseMs, pitch, call.argument<String>("id"))
                    result.success(null)
                }
                "speakScript" -> {
                    // a whole recording in one queue: [{t: text, p: pitch, v: voice?, g: silence after (ms), r: row}]
                    val raw = call.argument<List<*>>("lines") ?: emptyList<Any>()
                    val lines = raw.mapNotNull { e ->
                        val m = e as? Map<*, *> ?: return@mapNotNull null
                        val text = m["t"] as? String ?: return@mapNotNull null
                        SpeechEngine.ScriptLine(
                            text,
                            (m["p"] as? Number)?.toFloat() ?: 1.0f,
                            (m["v"] as? String)?.takeIf { it.isNotBlank() },
                            ((m["g"] as? Number)?.toLong() ?: 0L).coerceIn(0L, 4000L),
                            (m["r"] as? Number)?.toInt() ?: -1,
                        )
                    }
                    val rate = (call.argument<Number>("rate")?.toFloat() ?: 0.9f)
                    listener.unmuteNow()
                    talkRecording.pause()
                    speech.speakScript(lines, rate, call.argument<String>("id"))
                    result.success(null)
                }
                "ttsPrefetch" -> result.success(null)
                "playSfx" -> {
                    val kind = call.arguments as? String ?: ""
                    if (kind.isNotEmpty()) uiSound.play(kind)
                    result.success(null)
                }
                "stopSpeaking" -> {
                    speech.stop()
                    if (voiceUsed) voicePack.stop()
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
                "setWidget" -> {
                    val data = call.arguments as String
                    XueciWidget.save(applicationContext, data)
                    XueciStreakWidget.update(applicationContext)
                    result.success(null)
                }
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
                "donSweep" -> don().sweepOnOpen { main.post { result.success(it) } }
                "canListen" -> {
                    if (neuralAsr.isBundled() || canListen() || listener.available()) {
                        result.success(true)
                    } else {
                        // a Play install before its first speaking screen: the model is a download away
                        asrPack.available { ok -> result.success(ok) }
                    }
                }
                "asrPrepare" -> neuralAsr.prepare(this, { ev -> invokeUi("asrEv", ev) }) { r -> result.success(r) }
                // Huhu's own pictures (ArtPack.kt): where they are, one picture from the APK's assets, the Play pack
                "artLocate" -> result.success(artPack.locate())
                "artRead" -> artPack.read(call.arguments as? String ?: "") { bytes -> result.success(bytes) }
                "artFetch" -> artPack.fetch { r -> result.success(r) }
                "micGranted" -> result.success(micGranted())
                "listenStart" -> {
                    val args = call.arguments as? Map<*, *>
                    listenLimit = ((args?.get("limitMs") ?: call.arguments) as? Number)?.toLong() ?: Listen.LIMIT_MS
                    listenConversation = args?.get("conversation") == true
                    listenHotwords = (args?.get("hotwords") as? List<*>)?.mapNotNull { it as? String } ?: emptyList()
                    // Stop any active TTS or BCT recording before opening the speech recognizer.
                    speech.stop()
                    if (voiceUsed) voicePack.stop()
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
                        asrPack.available { here ->
                            if (here) result.success(true)
                            else listener.probeOnDeviceSupport { ok -> result.success(ok) }
                        }
                    }
                }
                "talkDownloadOnDevice" -> result.success(listener.triggerOnDeviceDownload())
                "voiceIndex" -> { voiceUsed = true; result.success(voicePack.index()) }
                "voicePlay" -> {
                    voiceUsed = true
                    listener.unmuteNow()
                    speech.stop()
                    talkRecording.pause()
                    if (ownUsed) ownVoice.stop()
                    val name = call.argument<String>("name") ?: ""
                    voicePack.play(name, call.argument<Boolean>("slow") == true) { ok -> result.success(ok) }
                }
                "voiceStop" -> { if (voiceUsed) voicePack.stop(); if (ownUsed) ownVoice.stop(); result.success(null) }
                // the learner's own recordings of 你's lines (OwnVoice): keep the last talkRecord, play, list, delete
                "ownKeep" -> {
                    ownUsed = true
                    val f = ownVoice.file(call.arguments as? String ?: "")
                    if (f == null) result.success(false) else talkRecording.keep(f) { ok -> result.success(ok) }
                }
                "ownPlay" -> {
                    ownUsed = true
                    listener.unmuteNow()
                    speech.stop()
                    talkRecording.pause()
                    if (voiceUsed) voicePack.stop()
                    ownVoice.play(call.arguments as? String ?: "") { ok -> result.success(ok) }
                }
                "ownList" -> { ownUsed = true; result.success(ownVoice.list()) }
                "ownDelete" -> { ownUsed = true; ownVoice.delete(call.arguments as? String); result.success(null) }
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
                "saveBackupFile" -> {
                    val name = call.argument<String>("name") ?: "Huhu-Chinese.huhulingo"
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes == null) {
                        result.success(false)
                    } else {
                        backupFile.save(name, bytes, REQ_BACKUP_SAVE) { ok -> result.success(ok) }
                    }
                }
                "shareBackupFile" -> {
                    val name = call.argument<String>("name") ?: "Huhu-Chinese.huhulingo"
                    val bytes = call.argument<ByteArray>("bytes")
                    val subject = call.argument<String>("subject") ?: "Huhu Chinese Backup"
                    result.success(bytes != null && backupFile.share(name, bytes, subject))
                }
                "pickBackupFile" -> backupFile.pick(REQ_BACKUP_PICK) { bytes -> result.success(bytes) }
                "takeBackupFile" -> {
                    val b = pendingBackupBytes
                    pendingBackupBytes = null
                    result.success(b)
                }
                "driveStatus" -> result.success(driveSync.status())
                "driveSignIn" -> driveSync.signIn(REQ_DRIVE_SIGNIN, REQ_DRIVE_CONSENT) { res -> result.success(res) }
                "driveSignOut" -> driveSync.signOut { result.success(null) }
                "driveDownload" -> driveSync.download { res -> result.success(res) }
                "driveUpload" -> {
                    val bytes = call.arguments as? ByteArray
                    if (bytes == null) {
                        result.success(mapOf("ok" to false, "error" to "error"))
                    } else {
                        driveSync.upload(bytes) { res -> result.success(res) }
                    }
                }
                "listen" -> listen(call.arguments as? String ?: "", result)
                else -> result.notImplemented()
            }
        }
    }

    // ---------------------------------------------------------------- speaking practice
    private fun recordTalk(result: MethodChannel.Result) {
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
        if (backupFile.onActivityResult(requestCode, resultCode, data, REQ_BACKUP_SAVE, REQ_BACKUP_PICK)) return
        if (driveSync.onActivityResult(requestCode, resultCode, data, REQ_DRIVE_SIGNIN, REQ_DRIVE_CONSENT)) return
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
        handleBackupViewIntent(intent)
        val w = intent.getStringExtra(XueciWordWidget.EXTRA_WORD) ?: return
        if (::channel.isInitialized) invokeUi("openWord", w) else widgetWord = w
    }

    override fun onResume() {
        super.onResume()
        bestModeId = -1 // the display may have changed (folding phones, external screens)
        boostRefresh(REFRESH_HOLD_OPEN_MS)
        Reminder.schedule(this)
        speech.refresh()
        if (!neuralAsr.isBundled()) listener.probeOnDeviceSupport()
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= android.content.ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN) {
            neuralAsr.unloadRecognizer()
        }
    }

    override fun onPause() {
        speech.stop()
        if (voiceUsed) voicePack.stop()
        if (ownUsed) ownVoice.stop()
        neuralAsr.cancelLive()
        listener.end()
        talkRecording.stop()
        talkRecording.pause()
        super.onPause()
    }

    override fun onDestroy() {
        main.removeCallbacksAndMessages(null)
        widgetIo.shutdownNow()
        backupFile.release()
        driveSync.release()
        talkRecording.release()
        if (voiceUsed) voicePack.release()
        if (ownUsed) ownVoice.release()
        neuralAsr.release()
        listener.release()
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
        private const val REQ_BACKUP_SAVE = 7304
        private const val REQ_BACKUP_PICK = 7305
        private const val REQ_DRIVE_SIGNIN = 7306
        private const val REQ_DRIVE_CONSENT = 7307
        private const val NOTIF_REQUEST = 7
        private const val REFRESH_HOLD_TOUCH_MS = 3_000L // after the last touch: flings and springs settle
        private const val REFRESH_HOLD_OPEN_MS = 5_000L // the opening and the first screen
    }
}
