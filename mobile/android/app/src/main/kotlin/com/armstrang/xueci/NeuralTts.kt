package com.armstrang.xueci

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.k2fsa.sherpa.onnx.OfflineTts
import com.k2fsa.sherpa.onnx.OfflineTtsConfig
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Embedded offline Mandarin Neural TTS powered by sherpa-onnx (vits-icefall-zh-aishell3, Apache-2.0).
 *
 * Features:
 * - Zero internet required; extracts bundled `.tar.xz` model once per install/update into `noBackupFilesDir`
 *   and loads it lazily off the UI thread via `newFromFile` (lower RAM than `AssetManager`).
 * - Curated female & male Mandarin voice presets (`neural:f1`, `neural:f2`, `neural:m1`, `neural:m2`).
 * - In-memory LRU PCM cache (up to 64 clips / 16 MB) so repeated taps play in <5 ms with zero inference.
 * - Transient ducking AudioFocus, muted-volume warning, multi-segment playback with silent pauses,
 *   and instant cancellation on stop/new utterance.
 */
class NeuralTts(
    context: Context,
    private val onEvent: (String) -> Unit,
    private val onLegacyDone: () -> Unit,
) {
    data class Preset(val id: String, val sid: Int)

    private class PcmCache(
        private val maxEntries: Int = 64,
        private val maxBytes: Int = 16 * 1024 * 1024,
    ) {
        private val map = LinkedHashMap<String, ShortArray>(maxEntries + 1, 0.75f, true)
        private var totalBytes = 0

        @Synchronized
        fun get(key: String): ShortArray? = map[key]

        @Synchronized
        fun put(key: String, pcm: ShortArray) {
            val bytes = pcm.size * 2
            if (bytes <= 0 || bytes > maxBytes / 2) return
            map.remove(key)?.let { totalBytes -= it.size * 2 }
            map[key] = pcm
            totalBytes += bytes
            val it = map.entries.iterator()
            while (it.hasNext() && (map.size > maxEntries || totalBytes > maxBytes)) {
                val eldest = it.next()
                totalBytes -= eldest.value.size * 2
                it.remove()
            }
        }

        @Synchronized
        fun clear() {
            map.clear()
            totalBytes = 0
        }
    }

    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xueci-neural-tts").apply { isDaemon = true }
    }
    private val audioManager = appCtx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val speechAttrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private val cache = PcmCache()
    private val generation = AtomicInteger(0)

    @Volatile private var engine: OfflineTts? = null
    @Volatile private var initFailed = false
    @Volatile private var released = false
    @Volatile private var selectedPresetId: String = DEFAULT_PRESET_ID

    private var activeTrack: AudioTrack? = null
    private val trackLock = Any()
    private var focusRequest: AudioFocusRequest? = null
    private var hasFocus = false

    private val hasLegacyAssets: Boolean by lazy {
        val files = runCatching { appCtx.assets.list(ASSET_DIR)?.toSet() }.getOrNull().orEmpty()
        files.contains("model.onnx") && files.contains("tokens.txt") && files.contains("lexicon.txt")
    }

    private val bundled: Boolean by lazy {
        SherpaPack.hasPack(appCtx, PACK_NAME) || hasLegacyAssets
    }

    fun isBundled(): Boolean = bundled && !initFailed

    fun warmUp() {
        if (!isBundled() || released) return
        worker.execute { ensureEngine() }
    }

    fun setPreset(voiceId: String?) {
        selectedPresetId = when {
            voiceId != null && PRESETS.any { it.id == voiceId } -> voiceId
            else -> DEFAULT_PRESET_ID
        }
    }

    fun presetsJson(activeVoicePref: String?): JSONArray {
        val arr = JSONArray()
        if (!isBundled()) return arr
        val effective = when {
            activeVoicePref == null -> DEFAULT_PRESET_ID
            PRESETS.any { it.id == activeVoicePref } -> activeVoicePref
            else -> null
        }
        for (p in PRESETS) {
            arr.put(
                JSONObject()
                    .put("name", p.id)
                    .put("locale", "zh-CN")
                    .put("quality", 500)
                    .put("offline", true)
                    .put("builtin", true)
                    .put("active", p.id == effective),
            )
        }
        return arr
    }

    fun speak(text: String, rate: Float = 0.9f) {
        speakSegments(listOf(text), rate, 0L)
    }

    fun speakSegments(segments: List<String>, rate: Float = 0.9f, pauseMs: Long = 280L) {
        val clean = segments.map { it.trim() }.filter { it.isNotEmpty() }
        if (clean.isEmpty() || released) return
        val gen = generation.incrementAndGet()
        stopTrackOnly()
        val speed = rate.coerceIn(0.55f, 1.45f)
        val preset = PRESETS.firstOrNull { it.id == selectedPresetId } ?: PRESETS.first()
        val uttId = "ntts_$gen"

        worker.execute {
            if (released || generation.get() != gen) return@execute
            val tts = ensureEngine()
            if (tts == null) {
                emit("error", mapOf("id" to uttId, "code" to -101))
                onLegacyDone()
                return@execute
            }
            val sr = tts.sampleRate().coerceAtLeast(8000)
            val maxSid = (tts.numSpeakers() - 1).coerceAtLeast(0)
            val sid = preset.sid.coerceIn(0, maxSid)

            val clips = ArrayList<ShortArray>(clean.size)
            for (seg in clean) {
                if (released || generation.get() != gen) return@execute
                val pcm = synthesizeOrCached(tts, seg, sid, speed)
                if (pcm != null && pcm.isNotEmpty()) clips.add(pcm)
            }
            if (released || generation.get() != gen) return@execute
            if (clips.isEmpty()) {
                emit("done", mapOf("id" to uttId))
                onLegacyDone()
                return@execute
            }

            val fullPcm = joinWithPause(clips, sr, pauseMs)
            playPcm(fullPcm, sr, gen, uttId)
        }
    }

    /**
     * Predictively synthesizes upcoming cards/sentences into [PcmCache] on the background TTS thread.
     * Never interrupts active speech and yields immediately if a real user utterance starts.
     */
    fun prefetch(texts: List<String>, rate: Float = 0.9f) {
        if (!isBundled() || released || texts.isEmpty()) return
        val clean = texts.map { it.trim() }.filter { it.isNotEmpty() && it.length <= 64 }.distinct().take(4)
        if (clean.isEmpty()) return
        val speed = rate.coerceIn(0.55f, 1.45f)
        val preset = PRESETS.firstOrNull { it.id == selectedPresetId } ?: PRESETS.first()
        val snapGen = generation.get()

        worker.execute {
            if (released || generation.get() != snapGen) return@execute
            val tts = ensureEngine() ?: return@execute
            val maxSid = (tts.numSpeakers() - 1).coerceAtLeast(0)
            val sid = preset.sid.coerceIn(0, maxSid)
            for (seg in clean) {
                if (released || generation.get() != snapGen) return@execute
                synthesizeOrCached(tts, seg, sid, speed)
            }
        }
    }

    fun stop(notify: Boolean = true) {
        val prev = generation.incrementAndGet()
        val stopped = stopTrackOnly()
        abandonFocus()
        if (notify && stopped) {
            emit("stop", mapOf("id" to "ntts_${prev - 1}"))
        }
    }

    fun release() {
        released = true
        generation.incrementAndGet()
        stopTrackOnly()
        abandonFocus()
        cache.clear()
        worker.execute {
            runCatching { engine?.free() }
            engine = null
        }
        worker.shutdown()
    }

    private fun ensureEngine(): OfflineTts? {
        engine?.let { return it }
        if (!bundled || initFailed || released) return null
        return try {
            val threads = (Runtime.getRuntime().availableProcessors() / 2).coerceIn(2, 4)
            val usePack = SherpaPack.hasPack(appCtx, PACK_NAME)
            val assetMgr: android.content.res.AssetManager?
            val modelPath: String
            val lexiconPath: String
            val tokensPath: String
            val fsts: String
            val fars: String

            if (usePack) {
                val dir = SherpaPack.ensureExtracted(appCtx, PACK_NAME) { d ->
                    File(d, "model.onnx").length() > 0L &&
                        File(d, "lexicon.txt").length() > 0L &&
                        File(d, "tokens.txt").length() > 0L
                } ?: run {
                    initFailed = true
                    return null
                }
                assetMgr = null
                modelPath = File(dir, "model.onnx").absolutePath
                lexiconPath = File(dir, "lexicon.txt").absolutePath
                tokensPath = File(dir, "tokens.txt").absolutePath
                fsts = listOf("phone.fst", "date.fst", "number.fst", "new_heteronym.fst")
                    .map { File(dir, it) }
                    .filter { it.isFile && it.length() > 0L }
                    .joinToString(",") { it.absolutePath }
                val farFile = File(dir, "rule.far")
                fars = if (farFile.isFile && farFile.length() > 0L) farFile.absolutePath else ""
            } else if (hasLegacyAssets) {
                val files = appCtx.assets.list(ASSET_DIR)?.toSet().orEmpty()
                assetMgr = appCtx.assets
                modelPath = "$ASSET_DIR/model.onnx"
                lexiconPath = "$ASSET_DIR/lexicon.txt"
                tokensPath = "$ASSET_DIR/tokens.txt"
                fsts = listOf("phone.fst", "date.fst", "number.fst", "new_heteronym.fst")
                    .filter { files.contains(it) }
                    .joinToString(",") { "$ASSET_DIR/$it" }
                fars = if (files.contains("rule.far")) "$ASSET_DIR/rule.far" else ""
            } else {
                return null
            }

            val config = OfflineTtsConfig(
                model = OfflineTtsModelConfig(
                    vits = OfflineTtsVitsModelConfig(
                        model = modelPath,
                        lexicon = lexiconPath,
                        tokens = tokensPath,
                    ),
                    numThreads = threads,
                    debug = false,
                    provider = "cpu",
                ),
                ruleFsts = fsts,
                ruleFars = fars,
                maxNumSentences = 1,
                silenceScale = 0.2f,
            )
            OfflineTts(assetManager = assetMgr, config = config).also { engine = it }
        } catch (_: Throwable) {
            initFailed = true
            null
        }
    }

    private fun synthesizeOrCached(tts: OfflineTts, text: String, sid: Int, speed: Float): ShortArray? {
        val key = "$sid|${(speed * 100f).roundToInt()}|$text"
        cache.get(key)?.let { return it }
        val generated = runCatching { tts.generate(text = text, sid = sid, speed = speed) }.getOrNull() ?: return null
        val samples = generated.samples
        if (samples.isEmpty()) return null
        val pcm = floatToPcm16(samples, generated.sampleRate.coerceAtLeast(8000))
        cache.put(key, pcm)
        return pcm
    }

    private fun floatToPcm16(samples: FloatArray, sampleRate: Int): ShortArray {
        val out = ShortArray(samples.size)
        val fade = min(samples.size / 4, (sampleRate * 0.005f).roundToInt().coerceAtLeast(16))
        for (i in samples.indices) {
            var v = samples[i]
            if (i < fade) v *= i.toFloat() / fade
            val tail = samples.size - 1 - i
            if (tail < fade) v *= tail.toFloat() / fade
            val clamped = v.coerceIn(-1.0f, 1.0f)
            out[i] = (clamped * 32767.0f).roundToInt().toShort()
        }
        return out
    }

    private fun joinWithPause(clips: List<ShortArray>, sampleRate: Int, pauseMs: Long): ShortArray {
        if (clips.size == 1) return clips.first()
        val gapSamples = ((sampleRate * pauseMs.coerceIn(0L, 1200L)) / 1000L).toInt()
        val total = clips.sumOf { it.size } + gapSamples * (clips.size - 1)
        val out = ShortArray(total)
        var pos = 0
        for (i in clips.indices) {
            val c = clips[i]
            System.arraycopy(c, 0, out, pos, c.size)
            pos += c.size
            if (i < clips.lastIndex) pos += gapSamples
        }
        return out
    }

    private fun playPcm(pcm: ShortArray, sampleRate: Int, gen: Int, uttId: String) {
        if (released || generation.get() != gen) return
        checkMediaVolume()
        requestFocus()
        val minBuf = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        ).coerceAtLeast(4096)
        val track = try {
            AudioTrack.Builder()
                .setAudioAttributes(speechAttrs)
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setBufferSizeInBytes(maxOf(minBuf, 4096))
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        } catch (_: Exception) {
            abandonFocus()
            emit("error", mapOf("id" to uttId, "code" to -102))
            onLegacyDone()
            return
        }

        synchronized(trackLock) {
            if (released || generation.get() != gen) {
                runCatching { track.release() }
                abandonFocus()
                return
            }
            activeTrack = track
        }

        var completed = false
        try {
            emit("start", mapOf("id" to uttId))
            track.play()
            var offset = 0
            val chunk = 1024
            while (offset < pcm.size && !released && generation.get() == gen) {
                val n = min(chunk, pcm.size - offset)
                val written = track.write(pcm, offset, n)
                if (written <= 0) break
                offset += written
            }
            if (!released && generation.get() == gen) {
                // Brief tail silence so AudioTrack drains the final buffer cleanly before releasing.
                val tail = ShortArray((sampleRate * 0.06f).roundToInt().coerceAtLeast(256))
                track.write(tail, 0, tail.size)
                completed = true
            }
        } catch (_: Exception) {
            if (!released && generation.get() == gen) {
                emit("error", mapOf("id" to uttId, "code" to -103))
            }
        } finally {
            synchronized(trackLock) {
                if (activeTrack === track) activeTrack = null
            }
            runCatching {
                if (track.playState == AudioTrack.PLAYSTATE_PLAYING) track.stop()
                track.release()
            }
            if (generation.get() == gen) {
                abandonFocus()
                if (completed) {
                    emit("done", mapOf("id" to uttId))
                    onLegacyDone()
                }
            }
        }
    }

    private fun stopTrackOnly(): Boolean {
        val track = synchronized(trackLock) {
            val t = activeTrack
            activeTrack = null
            t
        } ?: return false
        runCatching {
            track.pause()
            track.flush()
            track.stop()
        }
        return true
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
        private const val PACK_NAME = "tts"
        private const val ASSET_DIR = "sherpa/tts"
        const val DEFAULT_PRESET_ID = "neural:f1"
        const val SYSTEM_VOICE_ID = "system"

        // Curated vits-icefall-zh-aishell3 speaker presets (0..173)
        val PRESETS = listOf(
            Preset("neural:f1", 10),
            Preset("neural:f2", 33),
            Preset("neural:m1", 21),
            Preset("neural:m2", 45),
        )

        fun isNeuralPref(voicePref: String?): Boolean =
            voicePref == null || voicePref.isBlank() || voicePref.startsWith("neural:")
    }
}
