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

    /** what to say once the engine is ready (asked while it was still starting) */
    private var pending: (() -> Unit)? = null
    private var utteranceSeq = 0
    private var activeFinalId: String? = null
    /** the caller's id of each request (by sequence number), sent back with its events as "sid" */
    private val sidOf = HashMap<Int, String>()
    /** a recording's utterance id → the row (question) it belongs to, sent with its start event */
    private val rowOf = HashMap<String, Int>()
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

    /** [pitch] 1.0 = the voice as it is (the app no longer shifts it: a shifted voice sounds robotic) */
    fun speak(text: String, rate: Float = 0.9f, pitch: Float = 1.0f, sid: String? = null) {
        speakSegments(listOf(text), rate, 0L, pitch, sid)
    }

    /** Speaks one or more segments sequentially with silent pauses between them. */
    fun speakSegments(segments: List<String>, rate: Float = 0.9f, pauseMs: Long = 280L, pitch: Float = 1.0f, sid: String? = null) {
        val clean = segments.map { it.trim() }.filter { it.isNotEmpty() }
        if (clean.isEmpty()) return
        val clampedRate = rate.coerceIn(0.45f, 1.5f)
        val p = pitch.coerceIn(0.5f, 2.0f)
        when (state) {
            "ready" -> speakNow(clean, clampedRate, pauseMs, p, sid)
            "init" -> pending = { speakNow(clean, clampedRate, pauseMs, p, sid) }
            else -> emit("error", mapOf("code" to -100, "state" to state, "sid" to sid))
        }
    }

    /** One line of a recording: the text, its speaker's pitch and voice (null = the voice in use), the silence
     *  after it and the row (question) it belongs to. */
    class ScriptLine(val text: String, val pitch: Float, val voice: String?, val gapMs: Long, val row: Int)

    /**
     * Plays a whole recording (the HSK/BCT simulation's listening) as ONE queue: the first line flushes whatever was
     * playing, every other line and the silences between them are queued after it, so lines never cut each other off
     * and the engine itself keeps the time. Each line keeps its own voice and pitch (taken when it is queued).
     * Events carry [sid]; a line's start event carries its row; the last line's done event ends the recording.
     */
    fun speakScript(lines: List<ScriptLine>, rate: Float, sid: String?) {
        val clean = lines.filter { it.text.isNotBlank() }
        if (clean.isEmpty()) {
            emit("done", mapOf("id" to "", "sid" to sid))
            return
        }
        val clampedRate = rate.coerceIn(0.45f, 1.5f)
        when (state) {
            "ready" -> scriptNow(clean, clampedRate, sid)
            "init" -> pending = { scriptNow(clean, clampedRate, sid) }
            else -> emit("error", mapOf("code" to -100, "state" to state, "sid" to sid))
        }
    }

    fun stop(notify: Boolean = true) {
        pending = null
        val prev = activeFinalId
        activeFinalId = null
        runCatching { tts?.stop() }
        abandonFocus()
        if (notify && prev != null) {
            emit("stop", mapOf("id" to prev, "sid" to sidFor(prev)))
        }
    }

    fun release() {
        released = true
        pending = null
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
                    pending = null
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
                    val run = pending
                    pending = null
                    run?.invoke()
                } else {
                    pending = null
                }
            }
        }
        val created = try {
            if (enginePkg != null) TextToSpeech(appCtx, listener, enginePkg)
            else TextToSpeech(appCtx, listener)
        } catch (_: Exception) {
            state = "none"
            pending = null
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
                    emit("start", mapOf("id" to utteranceId, "sid" to sidFor(utteranceId), "row" to rowOf[utteranceId]))
                }
            }

            override fun onDone(utteranceId: String?) {
                main.post {
                    if (released || gen != generation || utteranceId == null) return@post
                    if (utteranceId == activeFinalId) {
                        activeFinalId = null
                        abandonFocus()
                        emit("done", mapOf("id" to utteranceId, "sid" to sidFor(utteranceId)))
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
                    emit("stop", mapOf("id" to utteranceId, "interrupted" to interrupted, "sid" to sidFor(utteranceId)))
                }
            }

            override fun onRangeStart(utteranceId: String?, start: Int, end: Int, frame: Int) {
                main.post {
                    if (released || gen != generation || utteranceId == null) return@post
                    emit("range", mapOf("id" to utteranceId, "start" to start, "end" to end, "sid" to sidFor(utteranceId)))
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
            emit("error", mapOf("id" to (utteranceId ?: ""), "code" to code, "sid" to utteranceId?.let { sidFor(it) }))
            if (isCurrent) onLegacyDone()
            if (code == TextToSpeech.ERROR_SERVICE || code == TextToSpeech.ERROR_INVALID_REQUEST) {
                bind(enginePkg = if (triedGoogleFallback) GOOGLE_TTS_PKG else null)
            }
        }
    }

    /** the caller's id of utterance "xc<seq>_…" */
    private fun sidFor(utteranceId: String): String? {
        if (!utteranceId.startsWith("xc")) return null
        val seq = utteranceId.substring(2).substringBefore('_').toIntOrNull() ?: return null
        return sidOf[seq]
    }

    private fun nextSeq(sid: String?): Int {
        val seq = ++utteranceSeq
        sidOf.keys.removeAll { it < seq - 16 }
        if (rowOf.size > 400) rowOf.clear()
        if (sid != null) sidOf[seq] = sid
        return seq
    }

    private fun scriptNow(lines: List<ScriptLine>, rate: Float, sid: String?) {
        val t = tts ?: return
        checkMediaVolume()
        requestFocus()
        runCatching {
            t.setAudioAttributes(speechAttrs)
            t.setSpeechRate(rate)
        }
        val seq = nextSeq(sid)
        val lastIdx = lines.lastIndex
        val finalId = "xc${seq}_$lastIdx"
        activeFinalId = finalId
        val base = runCatching { t.voice }.getOrNull()
        val all = runCatching { t.voices.orEmpty() }.getOrDefault(emptySet())
        var cur = base?.name
        var ok = true
        // a short silence first: on some phones the audio path wakes late and a one-word recording (BCT A's
        // 名片, 银行…) loses its first syllable; it also flushes whatever was playing
        val lead = runCatching { t.playSilentUtterance(200L, TextToSpeech.QUEUE_FLUSH, "xc${seq}_lead") }
            .getOrDefault(TextToSpeech.ERROR) == TextToSpeech.SUCCESS
        for ((i, l) in lines.withIndex()) {
            // voice and pitch are read when a line is queued, so each line keeps its speaker's
            val want = l.voice ?: base?.name
            if (want != null && want != cur) {
                val v = all.firstOrNull { it.name == want }
                if (v != null && runCatching { t.setVoice(v) }.getOrDefault(TextToSpeech.ERROR) == TextToSpeech.SUCCESS) cur = want
            }
            runCatching { t.setPitch(l.pitch.coerceIn(0.5f, 2.0f)) }
            val id = "xc${seq}_$i"
            rowOf[id] = l.row
            val mode = if (i == 0 && !lead) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
            val r = runCatching { t.speak(l.text.trim(), mode, null, id) }.getOrDefault(TextToSpeech.ERROR)
            if (r != TextToSpeech.SUCCESS) {
                ok = false
                break
            }
            if (l.gapMs > 0 && i < lastIdx) {
                runCatching { t.playSilentUtterance(l.gapMs.coerceAtMost(4000L), TextToSpeech.QUEUE_ADD, "xc${seq}_p$i") }
            }
        }
        if (base != null && cur != base.name) runCatching { t.setVoice(base) }
        runCatching { t.setPitch(1.0f) }
        if (!ok) {
            activeFinalId = null
            abandonFocus()
            emit("error", mapOf("id" to finalId, "code" to TextToSpeech.ERROR, "sid" to sid))
            onLegacyDone()
            bind(enginePkg = if (triedGoogleFallback) GOOGLE_TTS_PKG else null)
        }
    }

    private fun speakNow(segments: List<String>, rate: Float, pauseMs: Long, pitch: Float = 1.0f, sid: String? = null) {
        val t = tts ?: return
        checkMediaVolume()
        requestFocus()
        runCatching {
            t.setAudioAttributes(speechAttrs)
            t.setSpeechRate(rate)
            t.setPitch(pitch)
        }
        val seq = nextSeq(sid)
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
            emit("error", mapOf("id" to finalId, "code" to TextToSpeech.ERROR, "sid" to sid))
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
