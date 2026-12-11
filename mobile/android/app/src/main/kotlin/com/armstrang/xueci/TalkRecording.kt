package com.armstrang.xueci

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * One disposable BCT recording. Keeps PCM in memory, streams live RMS/elapsed events while capturing,
 * uses VOICE_RECOGNITION + NS/AGC when available, writes temp playback/raw files off the UI thread,
 * manages AudioFocus, and notifies Flutter on MediaPlayer completion/error.
 */
class TalkRecording(
    private val context: Context,
    private val onEvent: (String) -> Unit = {},
    private val onDone: () -> Unit = {},
) {
    private class Capture(val input: AudioRecord, val finish: (Map<String, Any>?) -> Unit) {
        val stopping = AtomicBoolean()
        val released = CountDownLatch(1)
    }

    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val audioManager = appCtx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val playbackAttrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private var capture: Capture? = null
    private var lastCapture: Capture? = null
    private var pcm: ByteArray? = null
    private var playbackFile: File? = null
    private var player: MediaPlayer? = null
    private var requestedPosition = 0
    private var preparing = false
    private var focusRequest: AudioFocusRequest? = null
    private var hasFocus = false

    @SuppressLint("MissingPermission")
    fun start(finish: (Map<String, Any>?) -> Unit) {
        if (capture != null) {
            finish(null)
            return
        }
        val prev = lastCapture
        clear()
        // Wait briefly for any prior AudioRecord.release() to finish so rapid re-record never hits STATE_UNINITIALIZED.
        if (prev != null) {
            io.execute {
                runCatching { prev.released.await(450, TimeUnit.MILLISECONDS) }
                main.post { startInternal(finish) }
            }
            return
        }
        startInternal(finish)
    }

    @SuppressLint("MissingPermission")
    private fun startInternal(finish: (Map<String, Any>?) -> Unit) {
        val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (min <= 0) {
            finish(null)
            return
        }
        val bufBytes = maxOf(8192, min * 2)
        val input = openInput(bufBytes)
        if (input == null) {
            finish(null)
            return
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
            finish(null)
            return
        }
        val active = Capture(input, finish)
        capture = active
        lastCapture = active
        Thread({
            runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO) }
            val bytes = ByteArrayOutputStream()
            val chunk = ByteArray(3200) // 100 ms chunks at 16 kHz mono 16-bit
            val maxBytes = RATE * 2 * MAX_SECONDS
            try {
                while (!active.stopping.get() && bytes.size() < maxBytes) {
                    val read = input.read(chunk, 0, minOf(chunk.size, maxBytes - bytes.size()))
                    if (read <= 0) break
                    bytes.write(chunk, 0, read)
                    val ms = bytes.size() * 1000 / (2 * RATE)
                    val db = chunkRmsDb(chunk, read)
                    main.post {
                        if (capture === active) {
                            onEvent(JSONObject().put("t", "rms").put("v", db).put("ms", ms).toString())
                        }
                    }
                }
            } finally {
                synchronized(active) {
                    if (!active.stopping.getAndSet(true)) runCatching { input.stop() }
                    runCatching { ns?.release() }
                    runCatching { agc?.release() }
                    runCatching { input.release() }
                    active.released.countDown()
                }
                val data = bytes.toByteArray()
                main.post {
                    if (capture === active) {
                        capture = null
                        // Require at least 300 ms of audio (RATE * 2 bytes/sec * 0.3s = 9600 bytes).
                        pcm = data.takeIf { it.size >= MIN_BYTES }
                        active.finish(pcm?.let { mapOf("ms" to it.size * 1000 / (2 * RATE), "peaks" to peaks(it)) })
                    }
                }
            }
        }, "xueci-talk-rec").start()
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

    fun stop() {
        val active = capture ?: return
        synchronized(active) {
            if (!active.stopping.getAndSet(true)) runCatching { active.input.stop() }
        }
    }

    fun clear() {
        val active = capture
        stop()
        capture = null
        active?.finish?.invoke(null)
        pcm = null
        requestedPosition = 0
        preparing = false
        abandonFocus()
        runCatching { player?.release() }
        player = null
        val old = playbackFile
        playbackFile = null
        if (old != null) io.execute { runCatching { old.delete() } }
    }

    /** Writes raw PCM to a temp file off the main thread for on-device transcription. */
    fun rawAsync(done: (File?) -> Unit) {
        val data = pcm
        if (data == null) {
            done(null)
            return
        }
        io.execute {
            val file = try {
                val f = File.createTempFile(PREFIX, ".pcm", appCtx.cacheDir)
                f.writeBytes(data)
                f
            } catch (_: Exception) {
                null
            }
            main.post { done(file) }
        }
    }

    /** Keeps the last recording as a WAV file at [file] (written off the UI thread); false when there is none. */
    fun keep(file: File, done: (Boolean) -> Unit) {
        val data = pcm
        if (data == null) {
            done(false)
            return
        }
        io.execute {
            val ok = runCatching {
                file.parentFile?.mkdirs()
                val tmp = File(file.parentFile, file.name + ".part")
                writeWav(tmp, data)
                check(tmp.renameTo(file) || (file.delete() && tmp.renameTo(file)))
            }.isSuccess
            main.post { done(ok) }
        }
    }

    fun position(): Int = runCatching { player?.currentPosition }.getOrNull() ?: requestedPosition

    fun seek(milliseconds: Int) {
        requestedPosition = milliseconds.coerceAtLeast(0)
        runCatching { player?.seekTo(requestedPosition) }
    }

    fun pause() {
        if (runCatching { player?.isPlaying == true }.getOrDefault(false)) {
            runCatching { player?.pause() }
        }
        abandonFocus()
    }

    fun play(done: (Boolean) -> Unit) {
        val current = player
        if (current != null && !preparing) {
            try {
                requestFocus()
                if (requestedPosition > 0 && abs(current.currentPosition - requestedPosition) > 150) {
                    current.seekTo(requestedPosition)
                }
                current.start()
                done(true)
            } catch (_: Exception) {
                resetPlayer()
                done(false)
            }
            return
        }
        val data = pcm
        if (data == null || preparing) {
            done(false)
            return
        }
        preparing = true
        io.execute {
            val file = try {
                val f = File.createTempFile(PREFIX, ".wav", appCtx.cacheDir)
                writeWav(f, data)
                f
            } catch (_: Exception) {
                null
            }
            main.post {
                if (file == null || pcm !== data) {
                    preparing = false
                    file?.delete()
                    done(false)
                    return@post
                }
                try {
                    playbackFile = file
                    val mp = MediaPlayer().apply {
                        setAudioAttributes(playbackAttrs)
                        setDataSource(file.absolutePath)
                        setOnPreparedListener { readyPlayer ->
                            preparing = false
                            if (player !== readyPlayer) {
                                runCatching { readyPlayer.release() }
                                done(false)
                                return@setOnPreparedListener
                            }
                            requestFocus()
                            if (requestedPosition > 0) runCatching { readyPlayer.seekTo(requestedPosition) }
                            runCatching { readyPlayer.start() }
                            done(true)
                        }
                        setOnCompletionListener {
                            requestedPosition = 0
                            abandonFocus()
                            onDone()
                        }
                        setOnErrorListener { _, _, _ ->
                            resetPlayer()
                            onDone()
                            true
                        }
                    }
                    player = mp
                    mp.prepareAsync()
                } catch (_: Exception) {
                    preparing = false
                    resetPlayer()
                    done(false)
                }
            }
        }
    }

    private fun resetPlayer() {
        abandonFocus()
        runCatching { player?.release() }
        player = null
        val old = playbackFile
        playbackFile = null
        if (old != null) io.execute { runCatching { old.delete() } }
    }

    private fun requestFocus() {
        val am = audioManager ?: return
        if (hasFocus) return
        val granted = if (Build.VERSION.SDK_INT >= 26) {
            val req = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(playbackAttrs)
                .setOnAudioFocusChangeListener { change ->
                    if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
                        main.post { pause() }
                    }
                }
                .build()
                .also { focusRequest = it }
            am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT) ==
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

    private fun chunkRmsDb(buf: ByteArray, len: Int): Double {
        var sum = 0.0
        val samples = len / 2
        if (samples <= 0) return -2.0
        for (i in 0 until samples) {
            val v = ((buf[2 * i].toInt() and 255) or (buf[2 * i + 1].toInt() shl 8)) / 32768.0
            sum += v * v
        }
        val rms = sqrt(sum / samples)
        val db = if (rms > 1e-6) 20.0 * log10(rms) else -60.0
        // Map -48..0 dB into Android SpeechRecognizer's familiar -2..10 rmsdB scale.
        return ((db + 48.0) / 48.0 * 12.0 - 2.0).coerceIn(-2.0, 10.0)
    }

    /** Log/dB-compressed waveform bars so normal speech (-24..-6 dB) is visually clear. */
    private fun peaks(audio: ByteArray): List<Int> {
        val samples = audio.size / 2
        if (samples <= 0) return List(40) { 8 }
        return List(40) { bar ->
            val start = samples * bar / 40
            val end = maxOf(start + 1, samples * (bar + 1) / 40).coerceAtMost(samples)
            var peak = 0
            for (i in start until end) {
                val value = (audio[2 * i].toInt() and 255) or (audio[2 * i + 1].toInt() shl 8)
                peak = maxOf(peak, abs(value))
            }
            val norm = peak / 32768.0
            val db = if (norm > 1e-5) 20.0 * log10(norm) else -60.0
            // -45 dB -> 8%, -3 dB -> 100%
            (((db + 45.0) / 42.0) * 92.0 + 8.0).toInt().coerceIn(8, 100)
        }
    }

    fun release() {
        clear()
        io.shutdownNow()
    }

    companion object {
        const val RATE = 16000
        private const val MAX_SECONDS = 30
        private const val MIN_BYTES = RATE * 2 * 3 / 10 // 300 ms
        private const val PREFIX = "bct-voice-"

        /** 16 kHz mono 16-bit PCM as a WAV file */
        fun writeWav(f: File, data: ByteArray) {
            val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
            header.put("RIFF".toByteArray()).putInt(36 + data.size).put("WAVEfmt ".toByteArray())
            header.putInt(16).putShort(1).putShort(1).putInt(RATE).putInt(RATE * 2).putShort(2).putShort(16)
            header.put("data".toByteArray()).putInt(data.size)
            f.outputStream().use { it.write(header.array()); it.write(data) }
        }

        /** Eagerly clean orphaned temp files left behind after a crash, off the UI thread. */
        fun cleanupStaleCache(context: Context) {
            Thread({
                runCatching {
                    context.cacheDir.listFiles { file -> file.name.startsWith(PREFIX) }?.forEach { it.delete() }
                }
            }, "xueci-cache-clean").start()
        }
    }
}
