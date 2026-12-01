package com.armstrang.xueci

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Crisp, serene offline synthesized UI sound cues (warm jade & bamboo pentatonic tones).
 *
 * - Zero audio asset files; each clip is generated mathematically once off the UI thread (~25 KB total RAM).
 * - Played via pre-loaded `AudioTrack(MODE_STATIC)` for <3 ms perceived latency with zero per-tap allocation.
 * - Strictly respects system mute / zero media volume and never grabs AudioFocus from active speech.
 */
class UiSound(context: Context) {
    private val appCtx = context.applicationContext
    private val audioManager = appCtx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val executor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xueci-ui-sound").apply { isDaemon = true }
    }
    private val attrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    private val tracks = HashMap<String, AudioTrack>(6)
    @Volatile private var prepared = false
    @Volatile private var released = false

    fun warmUp() {
        if (prepared || released) return
        executor.execute { ensurePrepared() }
    }

    fun play(kind: String) {
        if (released || kind.isBlank()) return
        executor.execute {
            if (released || isMuted()) return@execute
            ensurePrepared()
            val track = tracks[kind] ?: return@execute
            runCatching {
                if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                    track.stop()
                }
                track.reloadStaticData()
                track.play()
            }
        }
    }

    fun release() {
        released = true
        executor.execute {
            for (t in tracks.values) {
                runCatching {
                    if (t.playState == AudioTrack.PLAYSTATE_PLAYING) t.stop()
                    t.release()
                }
            }
            tracks.clear()
        }
        executor.shutdown()
    }

    private fun isMuted(): Boolean {
        val am = audioManager ?: return false
        return runCatching {
            am.getStreamVolume(AudioManager.STREAM_MUSIC) == 0 ||
                am.isStreamMute(AudioManager.STREAM_MUSIC) ||
                am.ringerMode == AudioManager.RINGER_MODE_SILENT
        }.getOrDefault(false)
    }

    private fun ensurePrepared() {
        if (prepared || released) return
        prepared = true
        val clips = mapOf(
            "tick" to synthTick(),
            "flip" to synthFlip(),
            "ok" to synthOk(),
            "combo" to synthCombo(),
            "done" to synthDone(),
        )
        for ((name, pcm) in clips) {
            if (released) return
            buildStaticTrack(pcm)?.let { tracks[name] = it }
        }
    }

    private fun buildStaticTrack(pcm: ShortArray): AudioTrack? {
        if (pcm.isEmpty()) return null
        val bytes = pcm.size * 2
        return try {
            val track = AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(RATE)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setBufferSizeInBytes(bytes)
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build()
            if (track.state != AudioTrack.STATE_INITIALIZED) {
                track.release()
                return null
            }
            val written = track.write(pcm, 0, pcm.size)
            if (written <= 0) {
                track.release()
                return null
            }
            track
        } catch (_: Throwable) {
            null
        }
    }

    /** Soft bamboo/woodblock stroke match tap (42 ms). */
    private fun synthTick(): ShortArray {
        val n = (RATE * 0.042).roundToInt()
        val out = ShortArray(n)
        for (i in 0 until n) {
            val t = i.toDouble() / RATE
            val attack = min(1.0, t / 0.002)
            val env = attack * exp(-t * 85.0)
            val f = 760.0 + 180.0 * exp(-t * 140.0)
            val s = 0.72 * sin(2.0 * PI * f * t) + 0.28 * sin(2.0 * PI * 1520.0 * t) * exp(-t * 110.0)
            out[i] = toShort(s * env * 0.34)
        }
        return out
    }

    /** Soft airy parchment card-flip cue (46 ms). */
    private fun synthFlip(): ShortArray {
        val n = (RATE * 0.046).roundToInt()
        val out = ShortArray(n)
        for (i in 0 until n) {
            val t = i.toDouble() / RATE
            val u = i.toDouble() / n
            val env = sin(PI * u) * exp(-t * 36.0)
            val f = 320.0 + 340.0 * u
            val s = 0.80 * sin(2.0 * PI * f * t) + 0.20 * sin(2.0 * PI * f * 1.5 * t)
            out[i] = toShort(s * env * 0.22)
        }
        return out
    }

    /** Warm jade single-chime for a correct answer (105 ms, C6 + soft fifth). */
    private fun synthOk(): ShortArray {
        val n = (RATE * 0.105).roundToInt()
        val out = ShortArray(n)
        for (i in 0 until n) {
            val t = i.toDouble() / RATE
            val attack = min(1.0, t / 0.003)
            val env = attack * exp(-t * 28.0)
            val s = 0.74 * sin(2.0 * PI * 1046.50 * t) +
                0.20 * sin(2.0 * PI * 1567.98 * t) * exp(-t * 12.0) +
                0.06 * sin(2.0 * PI * 2093.00 * t) * exp(-t * 24.0)
            out[i] = toShort(s * env * 0.30)
        }
        return out
    }

    /** Joyful rising two-note jade chime for flow-state combos (145 ms, G5 -> C6 -> E6 shimmer). */
    private fun synthCombo(): ShortArray {
        val n = (RATE * 0.145).roundToInt()
        val out = ShortArray(n)
        val split = (RATE * 0.048).roundToInt()
        for (i in 0 until n) {
            val t = i.toDouble() / RATE
            var acc = 0.0
            // Note 1: G5 (783.99 Hz)
            val env1 = min(1.0, t / 0.003) * exp(-t * 32.0)
            acc += (0.78 * sin(2.0 * PI * 783.99 * t) + 0.22 * sin(2.0 * PI * 1567.98 * t)) * env1
            // Note 2: C6 (1046.50 Hz) + E6 overtone starting at 48 ms
            if (i >= split) {
                val t2 = (i - split).toDouble() / RATE
                val env2 = min(1.0, t2 / 0.003) * exp(-t2 * 24.0)
                acc += (
                    0.72 * sin(2.0 * PI * 1046.50 * t2) +
                        0.28 * sin(2.0 * PI * 1318.51 * t2) * exp(-t2 * 10.0)
                    ) * env2
            }
            out[i] = toShort(acc * 0.28)
        }
        return out
    }

    /** Serene ascending Chinese pentatonic chord for completion / seal bloom (230 ms, C5-E5-G5-C6). */
    private fun synthDone(): ShortArray {
        val n = (RATE * 0.230).roundToInt()
        val out = ShortArray(n)
        val notes = doubleArrayOf(523.25, 659.25, 783.99, 1046.50)
        val offsets = doubleArrayOf(0.0, 0.036, 0.072, 0.108)
        for (i in 0 until n) {
            val t = i.toDouble() / RATE
            var acc = 0.0
            for (k in notes.indices) {
                val dt = t - offsets[k]
                if (dt < 0.0) continue
                val env = min(1.0, dt / 0.004) * exp(-dt * 16.0)
                val f = notes[k]
                acc += (0.80 * sin(2.0 * PI * f * dt) + 0.20 * sin(2.0 * PI * f * 2.0 * dt) * exp(-dt * 18.0)) * env
            }
            out[i] = toShort(acc * 0.22)
        }
        return out
    }

    private fun toShort(v: Double): Short =
        (v.coerceIn(-0.98, 0.98) * 32767.0).roundToInt().toShort()

    companion object {
        private const val RATE = 24000
    }
}
