package com.armstrang.xueci

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.play.core.assetpacks.AssetPackManager
import com.google.android.play.core.assetpacks.AssetPackManagerFactory
import com.google.android.play.core.assetpacks.AssetPackState
import com.google.android.play.core.assetpacks.AssetPackStateUpdateListener
import com.google.android.play.core.assetpacks.model.AssetPackStatus
import java.io.File
import java.util.concurrent.Executors

/**
 * Where Huhu's own pictures live (word pictures, chapter scenes, the cast; mobile/tool/make_art.py), and getting
 * them onto the phone (v2.1). Built the same way as [AsrPack].
 *
 * - The APK shared outside Play carries them inside its own assets (`assets/art/`). Flutter reads each picture
 *   through [read] (the AssetManager): no copy on disk.
 * - The Google Play bundle carries them as the on-demand asset pack `art_pack`. Play downloads it the first time a
 *   picture is wanted ([fetch], quietly: no question is asked; on mobile data Play may wait for Wi-Fi); Flutter then
 *   reads the files straight from the folder Play put them in.
 *
 * Without the pack every screen shows the hanzi instead, so nothing here ever needs to succeed.
 */
class ArtPack(context: Context) {
    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    private val manager: AssetPackManager? by lazy {
        runCatching { AssetPackManagerFactory.getInstance(appCtx) }.getOrNull()
    }

    /** whether the pictures are inside the APK's own assets (the APK shared outside Play, and debug builds) */
    private val inAssets: Boolean by lazy {
        runCatching { appCtx.assets.list(DIR)?.contains(INDEX) == true }.getOrDefault(false)
    }

    private var listener: AssetPackStateUpdateListener? = null // main thread only
    private val waiting = mutableListOf<(String) -> Unit>() // main thread only

    /**
     * Where the pictures are now: `{assets: true}` (read them through [read]), `{dir: "/…/art"}` (plain files, from
     * Play's folder) or null (not on the phone). Cheap: no download, no disk scan beyond one file.
     */
    fun locate(): Map<String, Any>? {
        if (inAssets) return mapOf("assets" to true)
        val base = runCatching { manager?.getPackLocation(PACK)?.assetsPath() }.getOrNull() ?: return null
        val dir = File(base, DIR)
        return if (File(dir, INDEX).isFile) mapOf("dir" to dir.absolutePath) else null
    }

    /** one picture from the APK's own assets, e.g. `words/82f9_679c.webp` (null when it is not there). Off the main
     *  thread; [done] runs on the main thread. */
    fun read(path: String, done: (ByteArray?) -> Unit) {
        if (path.contains("..") || path.startsWith("/")) return done(null)
        io.execute {
            val bytes = runCatching { appCtx.assets.open("$DIR/$path").use { it.readBytes() } }.getOrNull()
            main.post { done(bytes) }
        }
    }

    /**
     * Gets the pack onto the phone. [done] gets `ready`, `none` (Play can't deliver it here: not installed from Play,
     * or a bundle without the pack), `wait` (Play waits for Wi-Fi or the learner's yes; asked again next time) or
     * `fail`. Call on the main thread; a second call while one runs joins it.
     */
    fun fetch(done: (String) -> Unit) {
        if (locate() != null) return done("ready")
        val m = manager ?: return done("none")
        waiting += done
        if (listener != null) return
        val l = AssetPackStateUpdateListener { st -> onState(m, st) }
        listener = l
        runCatching {
            m.registerListener(l)
            m.fetch(listOf(PACK))
                .addOnSuccessListener { states -> states.packStates()[PACK]?.let { onState(m, it) } }
                .addOnFailureListener { main.post { finish(m, "none") } }
        }.onFailure { finish(m, "none") }
    }

    private fun onState(m: AssetPackManager, st: AssetPackState) {
        if (st.name() != PACK) return
        main.post {
            if (listener == null) return@post
            when (st.status()) {
                AssetPackStatus.COMPLETED -> finish(m, if (locate() != null) "ready" else "fail")
                AssetPackStatus.WAITING_FOR_WIFI, AssetPackStatus.REQUIRES_USER_CONFIRMATION -> finish(m, "wait")
                AssetPackStatus.FAILED, AssetPackStatus.CANCELED -> finish(m, "fail")
                AssetPackStatus.UNKNOWN -> finish(m, "none")
                else -> Unit
            }
        }
    }

    private fun finish(m: AssetPackManager, result: String) {
        listener?.let { runCatching { m.unregisterListener(it) } }
        listener = null
        val calls = waiting.toList()
        waiting.clear()
        for (c in calls) c(result)
    }

    companion object {
        const val PACK = "art_pack"
        private const val DIR = "art"
        private const val INDEX = "index.txt"
    }
}
