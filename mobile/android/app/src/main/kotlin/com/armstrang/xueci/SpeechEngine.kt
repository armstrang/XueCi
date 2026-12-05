package com.armstrang.xueci

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

/**
 * Mandarin TextToSpeech engine wrapper for Android (API 24+).
 *
 * Fixes initialization races, refreshes voice state on resume (after returning from system TTS settings),
 * ranks local offline high-quality zh-CN voices, falls back to Google Speech Services when an OEM engine
 * lacks Mandarin, manages transient ducking AudioFocus, supports multi-segment utterances with natural pauses,
 * and forwards rich utterance events (start/done/stop/error/range/muted) to Flutter.
 */
class SpeechEngine(
    private val context: Context,
    private val onState: (String) -> Unit,
    private val onEvent: (String) -> Unit,
    private val onLegacyDone: () -> Unit,
) {
    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val audioManager = appCtx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val speechAttrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private var tts: TextToSpeech? = null
    private var boundEngine: String? = null
    private var triedGoogleFallback = false
    private var preferredVoiceName: String? = null
    private var generation = 0
    @Volatile var state: String = "init" // init | ready | missing | unsupported | none
        private set

    private var pendingSegments: List<String>? = null
    private var pendingRate = 0.9f
    private var pendingPauseMs = 0L
    private var pendingPitch = 1.0f
    private var utteranceSeq = 0
    private var activeFinalId: String? = null
    private var focusRequest: AudioFocusRequest? = null
    private var hasFocus = false
    private var released = false

    fun start() {
        released = false
        triedGoogleFallback = false
        bind(enginePkg = null)
    }

    /** Re-probe voice availability (e.g. after returning from Android TTS Settings). */
    fun refresh(forceRebind: Boolean = false) {
        if (released) return
        val sysDefault = currentSystemDefaultEngine()
        val engineChanged = boundEngine != null && sysDefault != null && !triedGoogleFallback && sysDefault != boundEngine
        val t = tts
        if (forceRebind || t == null || state != "ready" || engineChanged) {
            if (state != "ready" || engineChanged || forceRebind) {
                triedGoogleFallback = false
                bind(enginePkg = null)
            }
            return
        }
        val next = configureLanguageAndVoice(t)
        if (next != state) {
            state = next
            onState(state)
        }
    }

    fun setPreferredVoice(name: String?) {
        val clean = name?.takeIf { it.isNotBlank() && it != "system" && !it.startsWith("neural:") }
        preferredVoiceName = clean
        val t = tts ?: return
        if (state == "ready") selectBestVoice(t)
    }

    /** Installed local zh-CN voices for Settings voice selector. */
    fun voicesJson(): String {
        val t = tts ?: return "[]"
        val arr = JSONArray()
        val currentName = runCatching { t.voice?.name }.getOrNull()
        val list = installedMandarinVoices(t)
        for (v in list) {
            arr.put(
                JSONObject()
                    .put("name", v.name)
                    .put("locale", v.locale.toLanguageTag())
                    .put("quality", v.quality)
                    .put("offline", !v.isNetworkConnectionRequired)
                    .put("active", v.name == currentName),
            )
        }
        return arr.toString()
    }

    /** [pitch] 1.0 = the voice as it is; the HSK simulation lowers it for 男 and raises it for 女 */
    fun speak(text: String, rate: Float = 0.9f, pitch: Float = 1.0f) {
        speakSegments(listOf(text), rate, 0L, pitch)
    }

    /** Speaks one or more segments sequentially with silent pauses between them. */
    fun speakSegments(segments: List<String>, rate: Float = 0.9f, pauseMs: Long = 280L, pitch: Float = 1.0f) {
        val clean = segments.map { it.trim() }.filter { it.isNotEmpty() }
        if (clean.isEmpty()) return
        val clampedRate = rate.coerceIn(0.45f, 1.5f)
        when (state) {
            "ready" -> speakNow(clean, clampedRate, pauseMs, pitch.coerceIn(0.5f, 2.0f))
            "init" -> {
                pendingSegments = clean
                pendingRate = clampedRate
                pendingPauseMs = pauseMs
                pendingPitch = pitch.coerceIn(0.5f, 2.0f)
            }
            else -> emit("error", mapOf("code" to -100, "state" to state))
        }
    }

    fun stop(notify: Boolean = true) {
        pendingSegments = null
        val prev = activeFinalId
        activeFinalId = null
        runCatching { tts?.stop() }
        abandonFocus()
        if (notify && prev != null) {
            emit("stop", mapOf("id" to prev))
        }
    }

    fun release() {
        released = true
        pendingSegments = null
        activeFinalId = null
        abandonFocus()
        val t = tts
        tts = null
        runCatching {
            t?.stop()
            t?.shutdown()
        }
    }

    private fun currentSystemDefaultEngine(): String? = runCatching {
        Settings.Secure.getString(appCtx.contentResolver, Settings.Secure.TTS_DEFAULT_SYNTH)
    }.getOrNull()

    private fun bind(enginePkg: String?) {
        val gen = ++generation
        val old = tts
        tts = null
        activeFinalId = null
        abandonFocus()
        runCatching {
            old?.stop()
            old?.shutdown()
        }
        state = "init"
        boundEngine = enginePkg ?: currentSystemDefaultEngine()

        // Capture in a 1-element array so synchronous OnInitListener callbacks never observe null.
        val holder = arrayOfNulls<TextToSpeech>(1)
        val listener = TextToSpeech.OnInitListener { status ->
            main.post {
                if (released || gen != generation) {
                    runCatching { holder[0]?.shutdown() }
                    return@post
                }
                val engine = holder[0] ?: tts
                if (status != TextToSpeech.SUCCESS || engine == null) {
                    if (!triedGoogleFallback && enginePkg == null && isGoogleTtsInstalled()) {
                        triedGoogleFallback = true
                        bind(GOOGLE_TTS_PKG)
                        return@post
                    }
                    state = "none"
                    pendingSegments = null
                    onState(state)
                    return@post
                }
                tts = engine
                runCatching { engine.setAudioAttributes(speechAttrs) }
                runCatching { engine.setPitch(1.0f) }
                attachProgressListener(engine, gen)

                val next = configureLanguageAndVoice(engine)
                if (next != "ready" && !triedGoogleFallback && enginePkg == null && isGoogleTtsInstalled(engine)) {
                    triedGoogleFallback = true
                    bind(GOOGLE_TTS_PKG)
                    return@post
                }
                state = next
                onState(state)
                if (state == "ready") {
                    val segs = pendingSegments
                    pendingSegments = null
                    if (segs != null) speakNow(segs, pendingRate, pendingPauseMs, pendingPitch)
                } else {
                    pendingSegments = null
                }
            }
        }
        val created = try {
            if (enginePkg != null) TextToSpeech(appCtx, listener, enginePkg)
            else TextToSpeech(appCtx, listener)
        } catch (_: Exception) {
            state = "none"
            pendingSegments = null
            onState(state)
            return
        }
        holder[0] = created
        tts = created
    }

    private fun isGoogleTtsInstalled(existing: TextToSpeech? = null): Boolean {
        val fromEngines = runCatching {
            existing?.engines?.any { it.name == GOOGLE_TTS_PKG } == true
        }.getOrDefault(false)
        if (fromEngines) return true
        return runCatching {
            appCtx.packageManager.getPackageInfo(GOOGLE_TTS_PKG, 0)
            true
        }.getOrDefault(false)
    }

    private fun configureLanguageAndVoice(t: TextToSpeech): String {
        val res = runCatching { t.setLanguage(Locale.SIMPLIFIED_CHINESE) }.getOrDefault(TextToSpeech.LANG_NOT_SUPPORTED)
        val base = when (res) {
            TextToSpeech.LANG_MISSING_DATA -> "missing"
            TextToSpeech.LANG_NOT_SUPPORTED -> "unsupported"
            else -> "ready"
        }
        if (base != "ready") {
            // Check whether local zh-CN voices exist anyway (some engines report odd codes until setVoice).
            val local = installedMandarinVoices(t)
            if (local.isEmpty()) return base
        }
        val picked = selectBestVoice(t)
        // Guard against Android reporting LANG_COUNTRY_AVAILABLE when the only zh-CN voice is NOT installed locally.
        if (picked == null) {
            val allZh = runCatching { t.voices.orEmpty().filter { isMandarinCn(it.locale) } }.getOrDefault(emptyList())
            if (allZh.isNotEmpty() && allZh.all { it.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) }) {
                return "missing"
            }
        }
        return "ready"
    }

    private fun isMandarinCn(locale: Locale?): Boolean {
        if (locale == null) return false
        val lang = locale.language.lowercase(Locale.US)
        if (lang != "zh" && lang != "cmn") return false
        val country = locale.country.uppercase(Locale.US)
        val script = locale.script
        return country == "CN" || script.equals("Hans", ignoreCase = true) || country.isEmpty()
    }

    private fun isAnyMandarin(locale: Locale?): Boolean {
        if (locale == null) return false
        val lang = locale.language.lowercase(Locale.US)
        if (lang != "zh" && lang != "cmn") return false
        val country = locale.country.uppercase(Locale.US)
        // Exclude Cantonese (HK/MO/yue); allow Mainland, Singapore, Taiwan Mandarin as fallback.
        return country != "HK" && country != "MO"
    }

    private fun installedMandarinVoices(t: TextToSpeech): List<Voice> {
        val voices = runCatching { t.voices.orEmpty() }.getOrDefault(emptyList())
        return voices
            .filter { v ->
                isAnyMandarin(v.locale) &&
                    !v.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)
            }
            .sortedWith(
                compareByDescending<Voice> { !it.isNetworkConnectionRequired }
                    .thenByDescending { isMandarinCn(it.locale) }
                    .thenByDescending { it.locale.country.equals("CN", ignoreCase = true) }
                    .thenByDescending { it.quality }
                    .thenBy { it.latency }
                    .thenBy { it.name },
            )
    }

    private fun selectBestVoice(t: TextToSpeech): Voice? {
        val candidates = installedMandarinVoices(t)
        if (candidates.isEmpty()) return null
        val chosen = preferredVoiceName?.let { pref -> candidates.firstOrNull { it.name == pref } }
            ?: candidates.first()
        runCatching { t.voice = chosen }
        return chosen
    }

    private fun attachProgressListener(t: TextToSpeech, gen: Int) {
        t.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {
                main.post {
                    if (released || gen != generation || utteranceId == null) return@post
                    emit("start", mapOf("id" to utteranceId))
                }
            }

            override fun onDone(utteranceId: String?) {
                main.post {
                    if (released || gen != generation || utteranceId == null) return@post
                    if (utteranceId == activeFinalId) {
                        activeFinalId = null
                        abandonFocus()
                        emit("done", mapOf("id" to utteranceId))
                        onLegacyDone()
                    }
                }
            }

            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                handleError(gen, utteranceId, TextToSpeech.ERROR)
            }

            override fun onError(utteranceId: String?, errorCode: Int) {
                handleError(gen, utteranceId, errorCode)
            }

            override fun onStop(utteranceId: String?, interrupted: Boolean) {
                main.post {
                    if (released || gen != generation || utteranceId == null) return@post
                    if (utteranceId == activeFinalId) {
                        activeFinalId = null
                        abandonFocus()
                    }
                    emit("stop", mapOf("id" to utteranceId, "interrupted" to interrupted))
                }
            }

            override fun onRangeStart(utteranceId: String?, start: Int, end: Int, frame: Int) {
                main.post {
                    if (released || gen != generation || utteranceId == null) return@post
                    emit("range", mapOf("id" to utteranceId, "start" to start, "end" to end))
                }
            }
        })
    }

    private fun handleError(gen: Int, utteranceId: String?, code: Int) {
        main.post {
            if (released || gen != generation) return@post
            val isCurrent = utteranceId == null || utteranceId == activeFinalId || utteranceId.startsWith("xc${utteranceSeq}_")
            if (isCurrent) {
                activeFinalId = null
                abandonFocus()
            }
            emit("error", mapOf("id" to (utteranceId ?: ""), "code" to code))
            if (isCurrent) onLegacyDone()
            if (code == TextToSpeech.ERROR_SERVICE || code == TextToSpeech.ERROR_INVALID_REQUEST) {
                bind(enginePkg = if (triedGoogleFallback) GOOGLE_TTS_PKG else null)
            }
        }
    }

    private fun speakNow(segments: List<String>, rate: Float, pauseMs: Long, pitch: Float = 1.0f) {
        val t = tts ?: return
        checkMediaVolume()
        requestFocus()
        runCatching {
            t.setAudioAttributes(speechAttrs)
            t.setSpeechRate(rate)
            t.setPitch(pitch)
        }
        val seq = ++utteranceSeq
        val lastIdx = segments.lastIndex
        val finalId = "xc${seq}_$lastIdx"
        activeFinalId = finalId

        var ok = true
        for (i in segments.indices) {
            val id = "xc${seq}_$i"
            val mode = if (i == 0) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
            val r = runCatching { t.speak(segments[i], mode, null, id) }.getOrDefault(TextToSpeech.ERROR)
            if (r != TextToSpeech.SUCCESS) {
                ok = false
                break
            }
            if (pauseMs > 0 && i < lastIdx) {
                runCatching { t.playSilentUtterance(pauseMs, TextToSpeech.QUEUE_ADD, "xc${seq}_p$i") }
            }
        }
        if (!ok) {
            activeFinalId = null
            abandonFocus()
            emit("error", mapOf("id" to finalId, "code" to TextToSpeech.ERROR))
            onLegacyDone()
            // Re-bind once in case the TTS service binder died in the background.
            bind(enginePkg = if (triedGoogleFallback) GOOGLE_TTS_PKG else null)
        }
    }

    private fun checkMediaVolume() {
        val am = audioManager ?: return
        val muted = runCatching {
            am.getStreamVolume(AudioManager.STREAM_MUSIC) == 0 || am.isStreamMute(AudioManager.STREAM_MUSIC)
        }.getOrDefault(false)
        if (muted) emit("muted", emptyMap())
    }

    private fun requestFocus() {
        val am = audioManager ?: return
        if (hasFocus) return
        val granted = if (Build.VERSION.SDK_INT >= 26) {
            val req = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(speechAttrs)
                .setAcceptsDelayedFocusGain(false)
                .setOnAudioFocusChangeListener { change ->
                    if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
                        main.post { stop(notify = true) }
                    }
                }
                .build()
                .also { focusRequest = it }
            am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK) ==
                AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
        hasFocus = granted
    }

    private fun abandonFocus() {
        val am = audioManager ?: return
        if (!hasFocus) return
        hasFocus = false
        if (Build.VERSION.SDK_INT >= 26) {
            focusRequest?.let { runCatching { am.abandonAudioFocusRequest(it) } }
        } else {
            @Suppress("DEPRECATION")
            runCatching { am.abandonAudioFocus(null) }
        }
    }

    private fun emit(type: String, extra: Map<String, Any?>) {
        val o = JSONObject().put("t", type)
        for ((k, v) in extra) if (v != null) o.put(k, v)
        onEvent(o.toString())
    }

    companion object {
        private const val GOOGLE_TTS_PKG = "com.google.android.tts"
    }
}
