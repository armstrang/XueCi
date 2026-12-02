package com.armstrang.xueci

import android.annotation.SuppressLint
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
import kotlin.math.log10
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Embedded offline Mandarin streaming ASR powered by sherpa-onnx
 * (`sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23`, int8 encoder/joiner, Apache-2.0).
 *
 * Supports:
 * 1. Real-time streaming microphone recognition with zero "ding" beep, zero restart gaps,
 *    and live `partial`/`rms` events matching [Listen].
 * 2. Offline recorded PCM file transcription for Bicara BCT on ALL Android 7+ (API 24+) devices.
 */
class NeuralAsr(
    context: Context,
    private val onEvent: (String) -> Unit,
) {
    private class LiveSession(val id: Int, val onDone: (String?) -> Unit) {
        val stopping = AtomicBoolean(false)
        val cancelled = AtomicBoolean(false)
        @Volatile var finished = false
    }

    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val fileExecutor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xueci-neural-asr-file").apply { isDaemon = true }
    }

    @Volatile private var recognizer: OnlineRecognizer? = null
    @Volatile private var initFailed = false
    @Volatile private var released = false

    private val recognizerLock = Any()
    private val liveSeq = AtomicInteger(0)
    private val fileSeq = AtomicInteger(0)
    @Volatile private var activeLive: LiveSession? = null

    private data class ModelFiles(
        val encoder: String,
        val decoder: String,
        val joiner: String,
        val tokens: String,
    )

    private val legacyAssetFiles: ModelFiles? by lazy {
        val files = runCatching { appCtx.assets.list(ASSET_DIR)?.toList() }.getOrNull().orEmpty()
        resolveFiles(files, prefix = "$ASSET_DIR/")
    }

    private fun resolveFiles(names: List<String>, prefix: String): ModelFiles? {
        val enc = names.firstOrNull { it.startsWith("encoder") && it.endsWith(".int8.onnx") }
            ?: names.firstOrNull { it.startsWith("encoder") && it.endsWith(".onnx") }
        val dec = names.firstOrNull { it.startsWith("decoder") && it.endsWith(".int8.onnx") }
            ?: names.firstOrNull { it.startsWith("decoder") && it.endsWith(".onnx") }
        val join = names.firstOrNull { it.startsWith("joiner") && it.endsWith(".int8.onnx") }
            ?: names.firstOrNull { it.startsWith("joiner") && it.endsWith(".onnx") }
        val tok = names.firstOrNull { it == "tokens.txt" }
        return if (enc != null && dec != null && join != null && tok != null) {
            ModelFiles("$prefix$enc", "$prefix$dec", "$prefix$join", "$prefix$tok")
        } else {
            null
        }
    }

    private fun resolveDir(dir: File): ModelFiles? {
        val names = dir.listFiles()?.filter { it.isFile && it.length() > 0L }?.map { it.name }.orEmpty()
        return resolveFiles(names, prefix = "${dir.absolutePath}${File.separator}")
    }

    fun isBundled(): Boolean = (SherpaPack.hasPack(appCtx, PACK_NAME) || legacyAssetFiles != null) && !initFailed

    /** Extracts the bundled `.tar.xz` ASR pack once per install/update without loading ONNX weights into RAM. */
    fun extractPackOnly() {
        if (!SherpaPack.hasPack(appCtx, PACK_NAME) || released) return
        fileExecutor.execute {
            if (!released) SherpaPack.ensureExtracted(appCtx, PACK_NAME) { resolveDir(it) != null }
        }
    }

    fun warmUp() {
        if (!isBundled() || released) return
        fileExecutor.execute { ensureRecognizer() }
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
            val rec = ensureRecognizer()
            if (rec == null || released || session.cancelled.get()) {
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

            val stream = runCatching { rec.createStream(formattedHotwords) }.getOrNull()
                ?: runCatching { rec.createStream() }.getOrNull()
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
            val startedAt = SystemClock.uptimeMillis()

            send("ready")

            try {
                while (!released && !session.stopping.get() && !session.cancelled.get()) {
                    if (SystemClock.uptimeMillis() - startedAt >= clampedLimit) break
                    val read = input.read(pcmShort, 0, pcmShort.size)
                    if (read <= 0) break

                    var sumSq = 0.0
                    for (i in 0 until read) {
                        val f = pcmShort[i] / 32768.0f
                        samples[i] = f
                        sumSq += f * f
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
                        val tail = FloatArray(RATE * 4 / 10) // 400 ms tail silence
                        stream.acceptWaveform(tail, RATE)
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
        fileExecutor.execute {
            try {
                if (released || fileSeq.get() != jobId) {
                    main.post { onDone(null) }
                    return@execute
                }
                val rec = ensureRecognizer()
                if (rec == null) {
                    main.post { onDone("!") }
                    return@execute
                }
                val raw = runCatching { pcmFile.readBytes() }.getOrNull()
                if (raw == null || raw.size < 2) {
                    main.post { onDone("[]") }
                    return@execute
                }
                val totalSamples = raw.size / 2
                val floats = FloatArray(totalSamples)
                for (i in 0 until totalSamples) {
                    val lo = raw[2 * i].toInt() and 0xFF
                    val hi = raw[2 * i + 1].toInt() shl 8
                    floats[i] = (lo or hi).toShort().toFloat() / 32768.0f
                }

                val pieces = mutableListOf<String>()
                synchronized(recognizerLock) {
                    val stream = runCatching { rec.createStream(formattedHotwords) }.getOrNull()
                        ?: rec.createStream()
                    try {
                        var off = 0
                        val step = 3200 // 200 ms chunks
                        while (off < floats.size && !released && fileSeq.get() == jobId) {
                            val n = min(step, floats.size - off)
                            stream.acceptWaveform(floats.copyOfRange(off, off + n), RATE)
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
                        if (!released && fileSeq.get() == jobId) {
                            stream.acceptWaveform(FloatArray(RATE / 2), RATE) // 500 ms tail silence
                            stream.inputFinished()
                            while (rec.isReady(stream)) {
                                rec.decode(stream)
                            }
                            val tail = rec.getResult(stream).text.trim()
                            if (tail.isNotEmpty()) pieces.add(tail)
                        }
                    } finally {
                        runCatching { stream.release() }
                    }
                }

                if (released || fileSeq.get() != jobId) {
                    main.post { onDone(null) }
                    return@execute
                }
                val text = joinParts(pieces, "", conversation = true)
                val out = if (text.isEmpty()) "[]" else JSONArray(listOf(text)).toString()
                main.post { onDone(out) }
            } catch (_: Throwable) {
                main.post { onDone("!") }
            } finally {
                runCatching { pcmFile.delete() }
            }
        }
    }

    fun cancelFileTranscription() {
        fileSeq.incrementAndGet()
    }

    fun release() {
        released = true
        cancelLive()
        cancelFileTranscription()
        fileExecutor.execute {
            synchronized(recognizerLock) {
                runCatching { recognizer?.release() }
                recognizer = null
            }
        }
        fileExecutor.shutdown()
    }

    private fun ensureRecognizer(): OnlineRecognizer? {
        recognizer?.let { return it }
        if (initFailed || released) return null
        val (assetMgr, files) = when {
            SherpaPack.hasPack(appCtx, PACK_NAME) -> {
                val dir = SherpaPack.ensureExtracted(appCtx, PACK_NAME) { resolveDir(it) != null }
                val extracted = dir?.let { resolveDir(it) }
                if (extracted == null) {
                    initFailed = true
                    return null
                }
                null to extracted
            }
            legacyAssetFiles != null -> appCtx.assets to legacyAssetFiles!!
            else -> return null
        }
        synchronized(recognizerLock) {
            recognizer?.let { return it }
            if (initFailed || released) return null
            return try {
                val threads = (Runtime.getRuntime().availableProcessors() / 2).coerceIn(2, 4)
                val config = OnlineRecognizerConfig(
                    featConfig = FeatureConfig(sampleRate = RATE, featureDim = 80),
                    modelConfig = OnlineModelConfig(
                        transducer = OnlineTransducerModelConfig(
                            encoder = files.encoder,
                            decoder = files.decoder,
                            joiner = files.joiner,
                        ),
                        tokens = files.tokens,
                        numThreads = threads,
                        debug = false,
                        provider = "cpu",
                        modelType = "zipformer",
                        modelingUnit = "cjkchar",
                    ),
                    endpointConfig = EndpointConfig(
                        rule1 = EndpointRule(false, 2.4f, 0.0f),
                        rule2 = EndpointRule(true, 1.4f, 0.0f),
                        rule3 = EndpointRule(false, 0.0f, 25.0f),
                    ),
                    enableEndpoint = true,
                    decodingMethod = "modified_beam_search",
                    maxActivePaths = 4,
                    hotwordsScore = 1.8f,
                )
                OnlineRecognizer(assetManager = assetMgr, config = config).also { recognizer = it }
            } catch (_: Throwable) {
                initFailed = true
                null
            }
        }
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
        if (session.finished) return
        session.finished = true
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
        private const val PACK_NAME = "asr"
        private const val ASSET_DIR = "sherpa/asr"
        private const val RATE = 16000
        private const val CHUNK_SAMPLES = 1600 // 100 ms
        private const val MAX_HOTWORDS = 30
    }
}
