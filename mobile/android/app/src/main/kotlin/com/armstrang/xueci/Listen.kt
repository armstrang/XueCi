package com.armstrang.xueci

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.AudioFormat
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognitionService
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.min

/**
 * Speaking practice inside the app: uses Android's SpeechRecognizer without a pop-up window.
 *
 * Optimizations:
 * - On Android 13+ (API 33+), verifies zh-CN on-device pack support via checkRecognitionSupport()
 *   before enabling recorded-audio transcription OR zero-gap segmented live listening.
 * - Preserves N-best hypotheses with CONFIDENCE_SCORES across all segments (both HSKK and Talk).
 * - Never mutes STREAM_MUSIC during offline file transcription, exposes unmuteNow() so TTS/playback
 *   is never silenced during the post-stop window, and never lets ambient noise (>2 dB) block offline->online fallback.
 * - Rescues lastPartial on stop()/timeout/no-match and caps consecutive recognizer errors with backoff.
 */
class Listen(private val act: Context, private val event: (String) -> Unit) {
    private var rec: SpeechRecognizer? = null
    private val main = Handler(Looper.getMainLooper())
    private val supportExecutor = Executors.newSingleThreadExecutor()
    private var done: ((String?) -> Unit)? = null

    private var tries: List<ComponentName?> = emptyList()
    private var service: ComponentName? = null
    private var serviceFound = false

    private val pieces = mutableListOf<String>()
    private val hypotheses = TalkHypotheses()
    private var conversation = false
    private var stopping = false
    private var startedAt = 0L
    private var heardSpeech = false
    private var lastPartial = ""
    private var consecutiveErrors = 0
    private var limitMs = LIMIT_MS
    private var session = 0L
    private var offline = true
    private var useOnDeviceLive = false

    @Volatile private var zhOnDeviceInstalled: Boolean? = null
    @Volatile private var zhOnDeviceDownloadable: Boolean = false

    private val quiet = Quiet(act.applicationContext)
    private var recording: File? = null
    private var source: ParcelFileDescriptor? = null

    fun available(): Boolean = SpeechRecognizer.isRecognitionAvailable(act)

    /** Verifies API 33+ on-device recognizer AND actual zh-CN language pack availability. */
    fun canTranscribeRecording(): Boolean {
        if (Build.VERSION.SDK_INT < 33 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(act)) return false
        return zhOnDeviceInstalled == true
    }

    /** Async check via API 33 checkRecognitionSupport so we never claim support when zh-CN isn't downloaded. */
    fun probeOnDeviceSupport(done: (Boolean) -> Unit = {}) {
        if (Build.VERSION.SDK_INT < 33 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(act)) {
            zhOnDeviceInstalled = false
            zhOnDeviceDownloadable = false
            main.post { done(false) }
            return
        }
        val probe = try {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(act)
        } catch (_: Exception) {
            zhOnDeviceInstalled = false
            main.post { done(false) }
            return
        }
        val intent = baseIntent(offlineFlag = true, minLenMs = 3000L)
        try {
            probe.checkRecognitionSupport(
                intent,
                supportExecutor,
                object : RecognitionSupportCallback {
                    override fun onSupportResult(support: RecognitionSupport) {
                        val installed = support.installedOnDeviceLanguages.any { isZhCn(it) }
                        val downloadable = support.supportedOnDeviceLanguages.any { isZhCn(it) }
                        zhOnDeviceInstalled = installed
                        zhOnDeviceDownloadable = !installed && downloadable
                        main.post {
                            runCatching { probe.destroy() }
                            done(installed)
                        }
                    }

                    override fun onError(error: Int) {
                        zhOnDeviceInstalled = false
                        main.post {
                            runCatching { probe.destroy() }
                            done(false)
                        }
                    }
                },
            )
        } catch (_: Exception) {
            zhOnDeviceInstalled = false
            main.post {
                runCatching { probe.destroy() }
                done(false)
            }
        }
    }

    fun triggerOnDeviceDownload(): Boolean {
        if (Build.VERSION.SDK_INT < 33 || !zhOnDeviceDownloadable) return false
        return try {
            val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(act)
            r.triggerModelDownload(baseIntent(offlineFlag = true, minLenMs = 3000L))
            main.postDelayed({ runCatching { r.destroy() } }, 1500)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun isZhCn(tag: String): Boolean {
        val n = tag.lowercase().replace('_', '-')
        return n == "zh-cn" || n == "cmn-hans-cn" || n == "zh-hans-cn" || n == "zh-hans"
    }

    /** At app start: give back the volume if the app was killed while it was muted. */
    fun recover() = quiet.recover()

    /** Immediately release post-stop mute so TTS or recording playback is never clipped. */
    fun unmuteNow() = quiet.off(0)

    /** The app closes: the volume comes back at once. */
    fun release() {
        finish(null)
        quiet.off(0)
        supportExecutor.shutdownNow()
    }

    private fun services(): List<ComponentName?> {
        val list = mutableListOf<ComponentName?>()
        val found = runCatching {
            act.packageManager.queryIntentServices(Intent(RecognitionService.SERVICE_INTERFACE), 0)
        }.getOrDefault(emptyList())
        // Prefer Google Speech Recognition & Synthesis (Android 12+) and Google App before OEM default.
        for (pkg in listOf("com.google.android.tts", "com.google.android.googlequicksearchbox")) {
            found.firstOrNull { it.serviceInfo.packageName == pkg }
                ?.let { list.add(ComponentName(it.serviceInfo.packageName, it.serviceInfo.name)) }
        }
        list.add(null)
        return list.distinct()
    }

    fun start(limit: Long = LIMIT_MS, conversation: Boolean = false, audio: File? = null, done: (String?) -> Unit) {
        finish(null)
        session++
        if (audio == null && !available()) {
            done("!")
            return
        }
        if (audio != null && (Build.VERSION.SDK_INT < 33 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(act))) {
            audio.delete()
            done("!")
            return
        }
        this.done = done
        recording = audio
        pieces.clear()
        hypotheses.reset()
        this.conversation = conversation
        stopping = false
        heardSpeech = false
        lastPartial = ""
        consecutiveErrors = 0
        serviceFound = false
        startedAt = SystemClock.uptimeMillis()
        limitMs = if (audio != null) {
            // File transcription needs headroom for cold-start + decode of up to 30s audio.
            limit.coerceIn(30_000L, 90_000L)
        } else {
            limit.coerceIn(3000L, if (conversation) TALK_MAX_MS else MAX_MS)
        }
        offline = true
        // Use Android 13+ on-device segmented live session when zh-CN pack is confirmed installed (zero gaps, zero ding).
        useOnDeviceLive = audio == null && Build.VERSION.SDK_INT >= 33 && zhOnDeviceInstalled == true
        tries = if (audio != null) listOf(null) else services()
        // Never mute STREAM_MUSIC during file transcription (no mic beep) or on-device segmented live mode.
        if (audio == null && !useOnDeviceLive) quiet.on()
        main.postDelayed(this.limit, limitMs)
        nextService()
    }

    private val limit = Runnable { stop() }

    /** Stop listening: what was heard so far comes back as the result. */
    fun stop() {
        if (done == null || stopping) return
        stopping = true
        try {
            rec?.stopListening()
        } catch (_: Exception) {
        }
        main.postDelayed(late, 2200)
    }

    private val late = Runnable {
        commitPartialIfNeeded()
        finish(answer())
    }

    private fun schedule(delay: Long = 0, action: () -> Unit) {
        val current = session
        main.postDelayed({
            if (done != null && session == current) action()
        }, delay)
    }

    fun end() = finish(null)

    fun cancelRecordingTranscription() {
        if (recording != null) finish(null)
    }

    private fun nextService() {
        if (done == null) return
        if (useOnDeviceLive) {
            // Fallback from on-device live mode to standard RecognitionService stack.
            useOnDeviceLive = false
            quiet.on()
        }
        if (tries.isEmpty()) {
            finish("!")
            return
        }
        service = tries.first()
        tries = tries.drop(1)
        listen()
    }

    private fun baseIntent(offlineFlag: Boolean, minLenMs: Long): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "zh-CN")
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, act.packageName)
            if (offlineFlag) putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 3000L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 3000L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, minLenMs)
        }

    private fun listen() {
        if (done == null) return
        if (stopping) {
            commitPartialIfNeeded()
            finish(answer())
            return
        }
        destroy()
        val cn = service
        val r = try {
            if ((recording != null || useOnDeviceLive) && Build.VERSION.SDK_INT >= 33) {
                SpeechRecognizer.createOnDeviceSpeechRecognizer(act)
            } else if (cn != null) {
                SpeechRecognizer.createSpeechRecognizer(act, cn)
            } else {
                SpeechRecognizer.createSpeechRecognizer(act)
            }
        } catch (_: Exception) {
            schedule { nextService() }
            return
        }
        rec = r
        r.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                serviceFound = true
                consecutiveErrors = 0
                send("ready")
            }

            override fun onBeginningOfSpeech() = send("begin")

            override fun onRmsChanged(rmsdB: Float) {
                // Do NOT set heardSpeech from ambient rmsdB; only real partial/final text counts.
                send("rms", rmsdB.toDouble())
            }

            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() = send("end")

            override fun onError(error: Int) {
                if (rec !== r) return
                send("err", error)
                if (recording != null) {
                    if (error == 12 || error == 13) zhOnDeviceInstalled = false
                    commitPartialIfNeeded()
                    finish(if (pieces.isEmpty()) "!" else answer())
                    return
                }
                if (useOnDeviceLive && !heardSpeech && pieces.isEmpty()) {
                    if (error == 12 || error == 13) zhOnDeviceInstalled = false
                    schedule(80) { nextService() }
                    return
                }
                when (error) {
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> finish("denied")
                    SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> {
                        if (stopping) {
                            commitPartialIfNeeded()
                            finish(answer())
                        } else {
                            restart()
                        }
                    }
                    else -> {
                        consecutiveErrors++
                        when {
                            offline && pieces.isEmpty() && error in OFFLINE_ERRORS -> {
                                offline = false
                                consecutiveErrors = 0
                                schedule(120) { listen() }
                            }
                            !serviceFound && !heardSpeech && pieces.isEmpty() -> schedule(80) { nextService() }
                            consecutiveErrors >= MAX_ERRORS -> {
                                commitPartialIfNeeded()
                                finish(if (pieces.isEmpty()) "!" else answer())
                            }
                            else -> {
                                val backoff = (120L shl min(3, consecutiveErrors - 1))
                                restart(backoff)
                            }
                        }
                    }
                }
            }

            override fun onSegmentResults(segmentResults: Bundle) {
                if (rec !== r) return
                recordSegment(segmentResults)
            }

            override fun onEndOfSegmentedSession() {
                if (rec === r) {
                    commitPartialIfNeeded()
                    finish(answer())
                }
            }

            private fun recordSegment(results: Bundle?) {
                if (rec !== r) return
                val heard = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION) ?: arrayListOf()
                val scores = results?.getFloatArray(SpeechRecognizer.CONFIDENCE_SCORES)
                val best = heard.firstOrNull()?.trim().orEmpty()
                if (best.isNotEmpty()) {
                    heardSpeech = true
                    consecutiveErrors = 0
                    lastPartial = ""
                    pieces.add(best)
                    hypotheses.add(heard, scores, if (conversation) "，" else "")
                    send("partial", joinedPieces())
                }
            }

            override fun onResults(results: Bundle?) {
                if (rec !== r) return
                recordSegment(results)
                if (recording != null || useOnDeviceLive) {
                    finish(if (pieces.isEmpty()) "!" else answer())
                    return
                }
                restart()
            }

            override fun onPartialResults(partialResults: Bundle?) {
                if (rec !== r) return
                val p = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim() ?: return
                if (p.isNotEmpty()) {
                    heardSpeech = true
                    lastPartial = p
                    val base = joinedPieces()
                    val sep = if (conversation && base.isNotEmpty() && base.last() !in "，。！？；：、,.!?;:") "，" else ""
                    send("partial", base + sep + p)
                }
            }

            override fun onEvent(eventType: Int, params: Bundle?) {}
        })

        val i = baseIntent(offlineFlag = offline, minLenMs = min(15000L, limitMs))
        try {
            source?.close()
            source = recording?.let { ParcelFileDescriptor.open(it, ParcelFileDescriptor.MODE_READ_ONLY) }
            if (Build.VERSION.SDK_INT >= 33) {
                source?.let {
                    i.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, it)
                    i.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                    i.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
                    i.putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, TalkRecording.RATE)
                    i.putExtra(RecognizerIntent.EXTRA_SEGMENTED_SESSION, RecognizerIntent.EXTRA_AUDIO_SOURCE)
                } ?: if (useOnDeviceLive) {
                    i.putExtra(
                        RecognizerIntent.EXTRA_SEGMENTED_SESSION,
                        RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS,
                    )
                } else Unit
            }
            r.startListening(i)
        } catch (_: Exception) {
            schedule { nextService() }
        }
    }

    private fun joinedPieces(): String {
        if (pieces.isEmpty()) return ""
        if (!conversation) return pieces.joinToString("")
        val sb = StringBuilder()
        for (p in pieces) {
            if (sb.isNotEmpty() && sb.last() !in "，。！？；：、,.!?;:") sb.append('，')
            sb.append(p)
        }
        return sb.toString()
    }

    private fun commitPartialIfNeeded() {
        val p = lastPartial.trim()
        if (p.isEmpty()) return
        lastPartial = ""
        pieces.add(p)
        hypotheses.add(listOf(p), null, if (conversation) "，" else "")
    }

    private fun restart(delayMs: Long = 100L) {
        if (done == null) return
        if (stopping || SystemClock.uptimeMillis() - startedAt >= limitMs - 300) {
            commitPartialIfNeeded()
            finish(answer())
            return
        }
        schedule(delayMs) { listen() }
    }

    private fun answer(): String {
        if (pieces.isEmpty()) return "[]"
        val out = hypotheses.answers()
        if (out.isNotEmpty()) return JSONArray(out).toString()
        return JSONArray(listOf(joinedPieces())).toString()
    }

    private fun send(t: String, v: Any? = null) {
        val o = JSONObject().put("t", t)
        if (v != null) o.put("v", v)
        event(o.toString())
    }

    private fun destroy() {
        val r = rec ?: return
        rec = null
        try {
            r.cancel()
            r.destroy()
        } catch (_: Exception) {
        }
    }

    private fun finish(answer: String?) {
        main.removeCallbacks(limit)
        main.removeCallbacks(late)
        val d = done
        done = null
        val wasFile = recording != null
        destroy()
        runCatching { source?.close() }
        source = null
        recording?.delete()
        recording = null
        lastPartial = ""
        if (!wasFile) quiet.off(450)
        d?.invoke(answer)
    }

    companion object {
        const val LIMIT_MS = 15000L
        private const val TALK_MAX_MS = 30000L
        const val MAX_MS = 300000L
        private const val MAX_ERRORS = 4
        private val OFFLINE_ERRORS = setOf(
            SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
            SpeechRecognizer.ERROR_NETWORK,
            SpeechRecognizer.ERROR_SERVER,
            SpeechRecognizer.ERROR_CLIENT,
            11 /* ERROR_SERVER_DISCONNECTED */,
            12 /* ERROR_LANGUAGE_NOT_SUPPORTED */,
            13 /* ERROR_LANGUAGE_UNAVAILABLE */,
        )
    }
}

private class Quiet(ctx: Context) {
    private val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val prefs = ctx.getSharedPreferences("quiet", Context.MODE_PRIVATE)
    private val main = Handler(Looper.getMainLooper())
    private var muted = false
    private val unmute = Runnable { give() }

    fun on() {
        main.removeCallbacks(unmute)
        if (muted) return
        try {
            if (am.isStreamMute(AudioManager.STREAM_MUSIC)) return
            prefs.edit().putBoolean("music", true).apply()
            am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_MUTE, 0)
            muted = true
        } catch (_: Exception) {
            prefs.edit().remove("music").apply()
        }
    }

    fun off(delayMs: Long) {
        main.removeCallbacks(unmute)
        if (!muted) return
        if (delayMs <= 0) give() else main.postDelayed(unmute, delayMs)
    }

    fun recover() {
        if (prefs.getBoolean("music", false)) give(force = true)
    }

    private fun give(force: Boolean = false) {
        if (!muted && !force) return
        muted = false
        try {
            am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_UNMUTE, 0)
        } catch (_: Exception) {
        }
        prefs.edit().remove("music").apply()
    }
}
