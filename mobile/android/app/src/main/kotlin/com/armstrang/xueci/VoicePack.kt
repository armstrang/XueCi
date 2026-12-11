package com.armstrang.xueci

import android.content.Context
import android.content.res.AssetFileDescriptor
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.net.ConnectivityManager
import android.os.Handler
import android.os.Looper
import com.google.android.play.core.assetpacks.AssetPackManager
import com.google.android.play.core.assetpacks.AssetPackManagerFactory
import com.google.android.play.core.assetpacks.AssetPackStateUpdateListener
import com.google.android.play.core.assetpacks.model.AssetPackStatus
import java.io.File

/**
 * The chapter dialogue voices (v2.1, "versi 2"): one Opus/WebM clip per dialogue line, made by
 * mobile/tool/make_voice.py, in the folder `voice/` (`index.json` + `clips/<name>.webm`).
 *
 * - The APK shared outside Play carries them in its own assets (one file, like the speech model).
 * - The Google Play bundle carries them as the on-demand asset pack `voice_pack`. [index] starts a quiet download
 *   the first time a dialogue screen asks, only on an unmetered network and never with a dialog
 *   (PENDING-JOSH: when to fetch); until it is there the app speaks with the phone's TTS.
 *
 * Plays one clip at a time with a MediaPlayer; never changes the pitch (slow = time-stretched at pitch 1).
 * Call everything on the main thread.
 */
class VoicePack(context: Context) {
    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())

    private val manager: AssetPackManager? by lazy {
        runCatching { AssetPackManagerFactory.getInstance(appCtx) }.getOrNull()
    }

    private val attrs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    /** the clips inside the APK's own assets (the APK shared outside Play, and debug builds) */
    private val inAssets: Boolean by lazy {
        runCatching { appCtx.assets.open("$DIR/$INDEX").close() }.isSuccess
    }

    private var player: MediaPlayer? = null
    private var playDone: ((Boolean) -> Unit)? = null
    private var started = false
    private var fetching: AssetPackStateUpdateListener? = null

    /** the folder Play put the pack in, when it is complete on the phone */
    private fun packDir(): File? {
        val base = runCatching { manager?.getPackLocation(PACK)?.assetsPath() }.getOrNull() ?: return null
        val dir = File(base, DIR)
        return if (File(dir, INDEX).isFile) dir else null
    }

    /** The clip index (json) when the clips are on the phone, else null (and a Play install may start fetching). */
    fun index(): String? {
        if (inAssets) {
            return runCatching { appCtx.assets.open("$DIR/$INDEX").bufferedReader().use { it.readText() } }.getOrNull()
        }
        val dir = packDir()
        if (dir != null) return runCatching { File(dir, INDEX).readText() }.getOrNull()
        fetchQuietly()
        return null
    }

    private fun fetchQuietly() {
        val m = manager ?: return
        if (fetching != null || metered()) return
        val l = AssetPackStateUpdateListener { st ->
            if (st.name() != PACK) return@AssetPackStateUpdateListener
            when (st.status()) {
                AssetPackStatus.COMPLETED, AssetPackStatus.FAILED, AssetPackStatus.CANCELED,
                AssetPackStatus.UNKNOWN, AssetPackStatus.WAITING_FOR_WIFI,
                AssetPackStatus.REQUIRES_USER_CONFIRMATION -> main.post { endFetch(m) }
                else -> Unit
            }
        }
        fetching = l
        runCatching {
            m.registerListener(l)
            m.fetch(listOf(PACK)).addOnFailureListener { main.post { endFetch(m) } }
        }.onFailure { endFetch(m) }
    }

    private fun endFetch(m: AssetPackManager) {
        fetching?.let { runCatching { m.unregisterListener(it) } }
        fetching = null
    }

    private fun metered(): Boolean {
        val cm = appCtx.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return true
        return runCatching { cm.isActiveNetworkMetered }.getOrDefault(true)
    }

    /**
     * Plays the clip [name] (as in the index, without `.webm`). [done] gets true once it has finished or was
     * stopped, false when it could not be played (the caller speaks the line with TTS instead).
     */
    fun play(name: String, slow: Boolean, done: (Boolean) -> Unit) {
        stop()
        if (!NAME.matches(name)) return done(false)
        val file = packDir()?.let { File(it, "$CLIPS/$name.webm") }
        var afd: AssetFileDescriptor? = null
        var made: MediaPlayer? = null
        try {
            val mp = MediaPlayer()
            made = mp
            mp.setAudioAttributes(attrs)
            if (file != null && file.isFile) {
                mp.setDataSource(file.absolutePath)
            } else if (inAssets) {
                val fd = appCtx.assets.openFd("$DIR/$CLIPS/$name.webm")
                afd = fd
                mp.setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
            } else {
                mp.release()
                return done(false)
            }
            player = mp
            playDone = done
            started = false
            mp.setOnPreparedListener { ready ->
                if (player !== ready) return@setOnPreparedListener
                if (slow) {
                    runCatching { ready.playbackParams = PlaybackParams().setSpeed(SLOW_SPEED).setPitch(1f) }
                }
                started = runCatching { ready.start() }.isSuccess
                if (!started) end(false)
            }
            mp.setOnCompletionListener { if (player === it) end(true) }
            mp.setOnErrorListener { p, _, _ ->
                if (player === p) end(started)
                true
            }
            mp.prepareAsync()
        } catch (_: Exception) {
            if (playDone != null) {
                end(false)
            } else {
                runCatching { made?.release() }
                done(false)
            }
        } finally {
            runCatching { afd?.close() }
        }
    }

    /** stops the clip that is playing (its caller hears true: it was played) */
    fun stop() {
        if (player != null) end(true)
    }

    private fun end(ok: Boolean) {
        val p = player
        player = null
        runCatching { p?.stop() }
        runCatching { p?.release() }
        val d = playDone
        playDone = null
        d?.invoke(ok)
    }

    fun release() {
        stop()
        manager?.let { endFetch(it) }
    }

    companion object {
        const val PACK = "voice_pack"
        private const val DIR = "voice"
        private const val INDEX = "index.json"
        private const val CLIPS = "clips"
        private const val SLOW_SPEED = 0.75f
        private val NAME = Regex("^[a-z0-9-]{1,40}$")
    }
}
