package com.armstrang.xueci

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import com.k2fsa.sherpa.onnx.EndpointConfig
import com.k2fsa.sherpa.onnx.EndpointRule
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OnlineModelConfig
import com.k2fsa.sherpa.onnx.OnlineRecognizer
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig
import com.k2fsa.sherpa.onnx.OnlineTransducerModelConfig
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Embedded offline Mandarin streaming ASR powered by sherpa-onnx
 * (`sherpa-onnx-streaming-zipformer-multi-zh-hans-int8-2023-12-13`, 14,000-hour multi-domain
 * Mandarin Zipformer2 int8, Apache-2.0).
 *
 * Supports:
 * 1. Real-time streaming microphone recognition with zero "ding" beep, zero restart gaps,
 *    and live `partial`/`rms` events matching [Listen].
 * 2. Offline recorded PCM file transcription for Bicara BCT on ALL Android 7+ (API 24+) devices,
 *    with DC-offset removal, soft gain normalization, silence padding, and dual hotword/raw decoding.
 *
 * Where the model comes from is [AsrPack]'s job (the APK's own assets, or the Play asset pack). It is loaded
 * only when a speaking screen opens ([prepare]) or a session starts, never at app start.
 *
 * One lock ([recognizerLock]) guards getting, using and freeing the native recognizer (v2.0.6 force-close
 * fix). Every user holds a use ([acquire] / [putBack]); [unloadRecognizer] (memory pressure) and [release]
 * (activity destroyed) never free the model while a session uses it: the last user frees it instead.
 *
 * v2.0.7: the model (well over 100 MB in memory) is also freed [IDLE_MS] after its last use, so it does not stay
 * loaded while the learner is on cards or lists; the next speaking screen or microphone tap loads it again.
 */
class NeuralAsr(
    context: Context,
    private val pack: AsrPack,
    private val onEvent: (String) -> Unit,
) {
    private class LiveSession(val id: Int, val onDone: (String?) -> Unit) {
        val stopping = AtomicBoolean(false)
        val cancelled = AtomicBoolean(false)
        // set once, atomically: cancelLive on the main thread and the audio thread may both try to finish a session,
        // and a second result.success() would crash the app ("Reply already submitted")
        val finished = AtomicBoolean(false)
    }

    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val fileExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xueci-neural-asr-file").apply { isDaemon = true }
    }

    @Volatile private var recognizer: OnlineRecognizer? = null
    @Volatile private var initFailed = false // final for this run of the app: the model never loads
    private var loadFails = 0 // guarded by recognizerLock: failed loads in this run of the app
    @Volatile private var released = false

    private val recognizerLock = Any()
    private var users = 0 // guarded by recognizerLock: sessions and jobs using [recognizer] now
    private var freeWhenIdle = false // guarded by recognizerLock: free it once the last user is done
    private val liveSeq = AtomicInteger(0)
    private val fileSeq = AtomicInteger(0)
    @Volatile private var activeLive: LiveSession? = null
    private val idleFree = Runnable { freeIfIdle() }

    /** The model is on the phone and has not failed to load: the app's own recognizer can listen now. */
    fun isBundled(): Boolean = !initFailed && !released && pack.locate() != null

    /**
     * Readies the model for a speaking screen: Play downloads the pack if it is not here yet ([AsrPack.fetch]),
     * then the model is loaded in the background. [onEv] gets the download's `{t: dl, v}` / `{t: wifi}` and
     * `{t: load}` while loading; [done] gets `ready`, `none` (no model for this install: the phone's own
     * recognizer is used) or `fail`. Main thread.
     */
    fun prepare(activity: Activity?, onEv: (String) -> Unit, done: (String) -> Unit) {
        if (released) return done("none")
        if (initFailed) return done("fail")
        if (pack.locate() != null) return load(onEv, done)
        pack.fetch(activity, onEv) { r -> if (r == "ready") load(onEv, done) else done(r) }
    }

    private fun load(onEv: (String) -> Unit, done: (String) -> Unit) {
        if (recognizer != null) return done("ready")
        onEv(JSONObject().put("t", "load").toString())
        val ok = runCatching {
            fileExecutor.execute {
                val rec = acquire()
                if (rec != null) putBack()
                main.post { done(if (rec != null) "ready" else "fail") }
            }
        }.isSuccess
        if (!ok) done("none")
    }

    @SuppressLint("MissingPermission")
    fun startLive(
        limitMs: Long,
        conversation: Boolean,
        hotwords: List<String> = emptyList(),
        onDone: (String?) -> Unit,
    ) {
        cancelLive()
        val sessionId = liveSeq.incrementAndGet()
        val session = LiveSession(sessionId, onDone)
        activeLive = session
        val clampedLimit = limitMs.coerceIn(3_000L, if (conversation) 30_000L else Listen.MAX_MS)
        val formattedHotwords = formatHotwords(hotwords)

        Thread({
            runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO) }
            val rec = acquire()
            if (rec == null) {
                finishLive(session, if (session.cancelled.get()) null else "!")
                return@Thread
            }
            try {
            if (released || session.cancelled.get()) {
                finishLive(session, if (session.cancelled.get()) null else "!")
                return@Thread
            }

            val minBuf = AudioRecord.getMinBufferSize(
                RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            if (minBuf <= 0) {
                finishLive(session, "!")
                return@Thread
            }
            val input = openInput(maxOf(8192, minBuf * 2))
            if (input == null) {
                finishLive(session, "!")
                return@Thread
            }

            val ns = runCatching {
                if (NoiseSuppressor.isAvailable()) NoiseSuppressor.create(input.audioSessionId)?.apply { enabled = true } else null
            }.getOrNull()
            val agc = runCatching {
                if (AutomaticGainControl.isAvailable()) AutomaticGainControl.create(input.audioSessionId)?.apply { enabled = true } else null
            }.getOrNull()

            try {
                input.startRecording()
                check(input.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            } catch (_: Exception) {
                runCatching { ns?.release() }
                runCatching { agc?.release() }
                runCatching { input.release() }
                finishLive(session, "!")
                return@Thread
            }

            val stream = synchronized(recognizerLock) {
                runCatching { rec.createStream(formattedHotwords) }.getOrNull()
                    ?: runCatching { rec.createStream() }.getOrNull()
            }
            if (stream == null) {
                runCatching { input.stop() }
                runCatching { ns?.release() }
                runCatching { agc?.release() }
                runCatching { input.release() }
                finishLive(session, "!")
                return@Thread
            }

            val pieces = mutableListOf<String>()
            val pcmShort = ShortArray(CHUNK_SAMPLES) // 100 ms at 16 kHz
            val samples = FloatArray(CHUNK_SAMPLES)
            var heardSpeech = false
            var lastEmitted = ""
            // 1-pole DC blocker (~12.7 Hz cutoff at 16 kHz) to remove hardware mic DC offset cleanly.
            var dcPrevX = 0.0f
            var dcPrevY = 0.0f
            val startedAt = SystemClock.uptimeMillis()

            // Prime encoder with 250 ms leading silence so initial consonants are never clipped.
            synchronized(recognizerLock) {
                if (!released && !session.cancelled.get()) {
                    stream.acceptWaveform(FloatArray(LEAD_SILENCE_SAMPLES), RATE)
                }
            }

            send("ready")

            try {
                while (!released && !session.stopping.get() && !session.cancelled.get()) {
                    if (SystemClock.uptimeMillis() - startedAt >= clampedLimit) break
                    val read = input.read(pcmShort, 0, pcmShort.size)
                    if (read <= 0) break

                    var sumSq = 0.0
                    for (i in 0 until read) {
                        val x = pcmShort[i] / 32768.0f
                        val y = (x - dcPrevX + DC_BLOCK_R * dcPrevY).coerceIn(-1.0f, 1.0f)
                        dcPrevX = x
                        dcPrevY = y
                        samples[i] = y
                        sumSq += y * y
                    }
                    val rms = sqrt(sumSq / read)
                    val db = if (rms > 1e-6) 20.0 * log10(rms) else -60.0
                    val scaledDb = ((db + 48.0) / 48.0 * 12.0 - 2.0).coerceIn(-2.0, 10.0)
                    send("rms", scaledDb)

                    val chunk = if (read == samples.size) samples else samples.copyOf(read)
                    synchronized(recognizerLock) {
                        if (released || session.cancelled.get()) return@synchronized
                        stream.acceptWaveform(chunk, RATE)
                        while (rec.isReady(stream)) {
                            rec.decode(stream)
                        }
                        val cur = rec.getResult(stream).text.trim()
                        if (cur.isNotEmpty() && !heardSpeech) {
                            heardSpeech = true
                            send("begin")
                        }
                        val combined = joinParts(pieces, cur, conversation)
                        if (combined.isNotEmpty() && combined != lastEmitted) {
                            lastEmitted = combined
                            send("partial", combined)
                        }
                        if (rec.isEndpoint(stream)) {
                            if (cur.isNotEmpty()) pieces.add(cur)
                            rec.reset(stream)
                        }
                    }
                }

                // Flush trailing frames so the final syllables are never clipped.
                if (!released && !session.cancelled.get()) {
                    synchronized(recognizerLock) {
                        stream.acceptWaveform(FloatArray(TAIL_SILENCE_SAMPLES), RATE)
                        stream.inputFinished()
                        while (rec.isReady(stream)) {
                            rec.decode(stream)
                        }
                        val tailText = rec.getResult(stream).text.trim()
                        if (tailText.isNotEmpty()) pieces.add(tailText)
                    }
                    send("end")
                }
            } catch (_: Exception) {
                if (!session.cancelled.get()) send("err", -1)
            } finally {
                runCatching { stream.release() }
                runCatching { input.stop() }
                runCatching { ns?.release() }
                runCatching { agc?.release() }
                runCatching { input.release() }
            }

            if (session.cancelled.get() || released) {
                finishLive(session, null)
            } else {
                val finalText = joinParts(pieces, "", conversation)
                val out = if (finalText.isEmpty()) "[]" else JSONArray(listOf(finalText)).toString()
                finishLive(session, out)
            }
            } finally {
                putBack()
            }
        }, "xueci-neural-asr-live").start()
    }

    /** Stops live capture and flushes what was spoken so far. */
    fun stopLive() {
        activeLive?.stopping?.set(true)
    }

    /** Cancels live capture without returning a transcript. */
    fun cancelLive() {
        val cur = activeLive ?: return
        cur.cancelled.set(true)
        cur.stopping.set(true)
        finishLive(cur, null)
    }

    /** Transcribes a recorded 16 kHz mono 16-bit PCM file completely offline (Android 7+). */
    fun transcribePcmFile(
        pcmFile: File,
        hotwords: List<String> = emptyList(),
        onDone: (String?) -> Unit,
    ) {
        val jobId = fileSeq.incrementAndGet()
        val formattedHotwords = formatHotwords(hotwords)
        val queued = runCatching {
            fileExecutor.execute {
                try {
                    if (released || fileSeq.get() != jobId) {
                        main.post { onDone(null) }
                        return@execute
                    }
                    val rec = acquire()
                    if (rec == null) {
                        main.post { onDone("!") }
                        return@execute
                    }
                    try {
                        val raw = runCatching { pcmFile.readBytes() }.getOrNull()
                        if (raw == null || raw.size < 2) {
                            main.post { onDone("[]") }
                            return@execute
                        }
                        val paddedFloats = preprocessRecordedPcm(raw)
                        val candidates = LinkedHashSet<String>(2)

                        val primary = decodeFloats(rec, paddedFloats, formattedHotwords, jobId)
                        if (primary == null) {
                            main.post { onDone(null) }
                            return@execute
                        }
                        if (primary.isNotEmpty()) candidates.add(primary)

                        // Run a second un-biased pass when hotwords were supplied so Bicara BCT can offer
                        // both transcripts if hotword biasing changed what the model heard.
                        if (formattedHotwords.isNotEmpty() && !released && fileSeq.get() == jobId) {
                            val rawPass = decodeFloats(rec, paddedFloats, "", jobId)
                            if (rawPass == null) {
                                main.post { onDone(null) }
                                return@execute
                            }
                            if (rawPass.isNotEmpty()) candidates.add(rawPass)
                        }

                        if (released || fileSeq.get() != jobId) {
                            main.post { onDone(null) }
                            return@execute
                        }
                        val out = if (candidates.isEmpty()) "[]" else JSONArray(candidates.toList()).toString()
                        main.post { onDone(out) }
                    } finally {
                        putBack()
                    }
                } catch (_: Throwable) {
                    main.post { onDone("!") }
                } finally {
                    runCatching { pcmFile.delete() }
                }
            }
        }.isSuccess
        if (!queued) {
            runCatching { pcmFile.delete() }
            main.post { onDone(null) }
        }
    }

    /**
     * Converts 16-bit little-endian mono PCM to normalized float samples with DC-offset removal,
     * gentle gain boost for quiet recordings (capped below clipping), and leading/trailing silence padding.
     */
    private fun preprocessRecordedPcm(raw: ByteArray): FloatArray {
        val totalSamples = raw.size / 2
        val core = FloatArray(totalSamples)
        var meanAcc = 0.0
        for (i in 0 until totalSamples) {
            val lo = raw[2 * i].toInt() and 0xFF
            val hi = raw[2 * i + 1].toInt() shl 8
            val v = (lo or hi).toShort().toFloat() / 32768.0f
            core[i] = v
            meanAcc += v
        }
        val mean = if (totalSamples > 0) (meanAcc / totalSamples).toFloat() else 0.0f
        var sumSq = 0.0
        var peak = 0.0f
        for (i in 0 until totalSamples) {
            val centered = core[i] - mean
            core[i] = centered
            sumSq += centered * centered
            val a = abs(centered)
            if (a > peak) peak = a
        }
        val rms = if (totalSamples > 0) sqrt(sumSq / totalSamples).toFloat() else 0.0f
        // Gently lift quiet voices toward target RMS without amplifying pure background silence or clipping peaks.
        val gain = if (rms > 0.0025f && rms < 0.08f && peak > 1e-4f) {
            min(min(0.08f / rms, 4.0f), 0.92f / peak)
        } else {
            1.0f
        }
        val padded = FloatArray(LEAD_SILENCE_SAMPLES + totalSamples + TAIL_SILENCE_SAMPLES)
        if (gain != 1.0f) {
            for (i in 0 until totalSamples) {
                padded[LEAD_SILENCE_SAMPLES + i] = (core[i] * gain).coerceIn(-1.0f, 1.0f)
            }
        } else {
            System.arraycopy(core, 0, padded, LEAD_SILENCE_SAMPLES, totalSamples)
        }
        return padded
    }

    private fun decodeFloats(
        rec: OnlineRecognizer,
        paddedFloats: FloatArray,
        hotwords: String,
        jobId: Int,
    ): String? {
        val pieces = mutableListOf<String>()
        synchronized(recognizerLock) {
            if (released || fileSeq.get() != jobId) return null
            val stream = runCatching { rec.createStream(hotwords) }.getOrNull()
                ?: rec.createStream()
            try {
                var off = 0
                val step = 3200 // 200 ms chunks
                while (off < paddedFloats.size && !released && fileSeq.get() == jobId) {
                    val n = min(step, paddedFloats.size - off)
                    stream.acceptWaveform(paddedFloats.copyOfRange(off, off + n), RATE)
                    while (rec.isReady(stream)) {
                        rec.decode(stream)
                    }
                    if (rec.isEndpoint(stream)) {
                        val seg = rec.getResult(stream).text.trim()
                        if (seg.isNotEmpty()) pieces.add(seg)
                        rec.reset(stream)
                    }
                    off += n
                }
                if (released || fileSeq.get() != jobId) return null
                stream.inputFinished()
                while (rec.isReady(stream)) {
                    rec.decode(stream)
                }
                val tail = rec.getResult(stream).text.trim()
                if (tail.isNotEmpty()) pieces.add(tail)
            } finally {
                runCatching { stream.release() }
            }
        }
        return joinParts(pieces, "", conversation = true)
    }

    fun cancelFileTranscription() {
        fileSeq.incrementAndGet()
    }

    /**
     * Frees the loaded model (~70–90 MB native RAM) when the app is backgrounded or under memory pressure.
     * While a session or a recording job uses it, it is only marked: the last user frees it. The next
     * speaking session loads it again in about a second.
     */
    fun unloadRecognizer() {
        if (released || recognizer == null) return
        // never block the main thread on the lock: a load may hold it for a second or two
        Thread({
            synchronized(recognizerLock) {
                if (users == 0) freeLocked() else freeWhenIdle = true
            }
        }, "xueci-neural-asr-unload").start()
    }

    fun release() {
        released = true
        main.removeCallbacks(idleFree)
        cancelLive()
        cancelFileTranscription()
        Thread({
            synchronized(recognizerLock) {
                if (users == 0) freeLocked() else freeWhenIdle = true
            }
        }, "xueci-neural-asr-release").start()
        fileExecutor.shutdown()
    }

    private fun freeLocked() {
        val rec = recognizer ?: return
        recognizer = null
        freeWhenIdle = false
        runCatching { rec.release() }
    }

    /**
     * Takes one use of the recognizer, loading it first when needed; null when there is no model, it failed to
     * load or the app is closing. Every non-null answer must be followed by one [putBack].
     */
    private fun acquire(): OnlineRecognizer? {
        main.removeCallbacks(idleFree)
        synchronized(recognizerLock) {
            if (released || initFailed) return null
            recognizer?.let {
                users++
                freeWhenIdle = false
                return it
            }
        }
        val model = pack.locate() ?: return null
        synchronized(recognizerLock) {
            if (released || initFailed) return null
            val rec = recognizer ?: build(model)?.also { recognizer = it } ?: return null
            users++
            freeWhenIdle = false
            return rec
        }
    }

    /** Gives back one use; the last user frees the model when that was asked for meanwhile. */
    private fun putBack() {
        synchronized(recognizerLock) {
            if (users > 0) users--
            if (users == 0 && (freeWhenIdle || released)) freeLocked()
            if (users == 0 && recognizer != null) {
                main.removeCallbacks(idleFree)
                main.postDelayed(idleFree, IDLE_MS)
            }
        }
    }

    /** [IDLE_MS] after the last use: frees the model when nobody took it again meanwhile (never blocks main). */
    private fun freeIfIdle() {
        if (released || recognizer == null) return
        Thread({
            synchronized(recognizerLock) {
                if (users == 0) freeLocked()
            }
        }, "xueci-neural-asr-idle").start()
    }

    /**
     * Builds the recognizer (holding [recognizerLock]). A failed load can be passing (too little memory at that
     * moment, which is likelier since the model is freed after [IDLE_MS] and loaded again more often), so the next
     * speaking session tries again; after [MAX_LOAD_FAILS] failures in one run of the app it stops trying.
     */
    private fun build(model: AsrPack.Model): OnlineRecognizer? = try {
        val threads = (Runtime.getRuntime().availableProcessors() / 2).coerceIn(2, 4)
        val config = OnlineRecognizerConfig(
            featConfig = FeatureConfig(sampleRate = RATE, featureDim = 80),
            modelConfig = OnlineModelConfig(
                transducer = OnlineTransducerModelConfig(
                    encoder = model.encoder,
                    decoder = model.decoder,
                    joiner = model.joiner,
                ),
                tokens = model.tokens,
                numThreads = threads,
                debug = false,
                provider = "cpu",
                modelType = "", // auto-detect zipformer2 / zipformer from ONNX metadata
                modelingUnit = "cjkchar",
            ),
            endpointConfig = EndpointConfig(
                rule1 = EndpointRule(false, 2.8f, 0.0f),
                rule2 = EndpointRule(true, 1.8f, 0.0f),
                rule3 = EndpointRule(false, 0.0f, 28.0f),
            ),
            enableEndpoint = true,
            decodingMethod = "modified_beam_search",
            maxActivePaths = 6,
            hotwordsScore = 1.5f,
        )
        OnlineRecognizer(assetManager = model.assets, config = config)
    } catch (_: Throwable) {
        loadFails++
        if (loadFails >= MAX_LOAD_FAILS) initFailed = true
        null
    }

    /**
     * Formats Mandarin phrases for sherpa-onnx `cjkchar` hotword biasing:
     * one CJK phrase per line with spaces between characters (e.g. `"合 同\n发 票"`), capped at 30 entries.
     */
    private fun formatHotwords(raw: List<String>): String {
        if (raw.isEmpty()) return ""
        val seen = LinkedHashSet<String>(32)
        val buf = StringBuilder()
        for (item in raw) {
            if (seen.size >= MAX_HOTWORDS) break
            buf.setLength(0)
            for (ch in item) {
                if (ch in '\u4E00'..'\u9FFF') buf.append(ch)
            }
            if (buf.length in 2..10) {
                val spaced = buf.toString().toCharArray().joinToString(" ")
                seen.add(spaced)
            }
        }
        return seen.joinToString("\n")
    }

    @SuppressLint("MissingPermission")
    private fun openInput(bufBytes: Int): AudioRecord? {
        for (source in intArrayOf(MediaRecorder.AudioSource.VOICE_RECOGNITION, MediaRecorder.AudioSource.MIC)) {
            val rec = try {
                AudioRecord(source, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, bufBytes)
            } catch (_: Exception) {
                null
            }
            if (rec != null && rec.state == AudioRecord.STATE_INITIALIZED) return rec
            runCatching { rec?.release() }
        }
        return null
    }

    private fun finishLive(session: LiveSession, answer: String?) {
        if (!session.finished.compareAndSet(false, true)) return
        if (activeLive === session) activeLive = null
        main.post { session.onDone(answer) }
    }

    private fun joinParts(pieces: List<String>, tail: String, conversation: Boolean): String {
        val all = if (tail.isNotEmpty()) pieces + tail else pieces
        if (all.isEmpty()) return ""
        if (!conversation) return all.joinToString("")
        val sb = StringBuilder()
        for (p in all) {
            if (p.isEmpty()) continue
            if (sb.isNotEmpty() && sb.last() !in "，。！？；：、,.!?;:") sb.append('，')
            sb.append(p)
        }
        return sb.toString()
    }

    private fun send(t: String, v: Any? = null) {
        val o = JSONObject().put("t", t)
        if (v != null) o.put("v", v)
        onEvent(o.toString())
    }

    companion object {
        private const val RATE = 16000
        private const val CHUNK_SAMPLES = 1600 // 100 ms
        private const val LEAD_SILENCE_SAMPLES = 4000 // 250 ms
        private const val TAIL_SILENCE_SAMPLES = 8000 // 500 ms
        private const val DC_BLOCK_R = 0.995f
        private const val MAX_HOTWORDS = 30
        /** how long the model stays loaded after its last use (v2.0.7) */
        private const val IDLE_MS = 90_000L
        /** failed model loads in one run of the app before the app's own recognizer is given up until a restart */
        private const val MAX_LOAD_FAILS = 3
    }
}
