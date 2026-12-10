package com.armstrang.xueci

import android.app.Activity
import android.content.Context
import android.content.res.AssetManager
import android.os.Handler
import android.os.Looper
import com.google.android.play.core.assetpacks.AssetPackManager
import com.google.android.play.core.assetpacks.AssetPackManagerFactory
import com.google.android.play.core.assetpacks.AssetPackState
import com.google.android.play.core.assetpacks.AssetPackStateUpdateListener
import com.google.android.play.core.assetpacks.model.AssetPackStatus
import org.json.JSONObject
import java.io.File

/**
 * Where the offline speech model lives, and getting it onto the phone (v2.0.6).
 *
 * - The APK shared outside Play carries the model inside its own assets (`assets/sherpa/asr/`). It is read
 *   from there by sherpa-onnx through the AssetManager: no copy on disk.
 * - The Google Play bundle carries it as the on-demand asset pack `asr_pack`. Play downloads it the first time a
 *   speaking screen opens ([fetch]); the files are then read straight from the folder Play put them in.
 *
 * Builds before v2.0.6 unpacked a `.tar.xz` into `noBackupFilesDir/sherpa/` (a second ~73 MB copy):
 * [cleanOldCopy] deletes it.
 */
class AsrPack(context: Context) {
    /** The model's four files and how to open them (assets: through [assets]; otherwise plain file paths). */
    class Model(
        val assets: AssetManager?,
        val encoder: String,
        val decoder: String,
        val joiner: String,
        val tokens: String,
    )

    private val appCtx = context.applicationContext
    private val main = Handler(Looper.getMainLooper())

    private val manager: AssetPackManager? by lazy {
        runCatching { AssetPackManagerFactory.getInstance(appCtx) }.getOrNull()
    }

    /** The model inside the APK's own assets (the APK shared outside Play, and debug builds). */
    private val inAssets: Model? by lazy {
        val names = runCatching { appCtx.assets.list(DIR)?.toList() }.getOrNull().orEmpty()
        resolve(names, "$DIR/")?.let { Model(appCtx.assets, it[0], it[1], it[2], it[3]) }
    }

    /** null until asked; then whether Play can deliver the pack to this install */
    @Volatile private var playKnows: Boolean? = null

    private var listener: AssetPackStateUpdateListener? = null // main thread only
    private val waiting = mutableListOf<(String) -> Unit>() // main thread only
    private var asked = false // main thread only: the cellular / update question was shown for this fetch

    /** The model when it is on the phone now (cheap: no download, no disk scan beyond one folder). */
    fun locate(): Model? {
        inAssets?.let { return it }
        val base = runCatching { manager?.getPackLocation(PACK)?.assetsPath() }.getOrNull() ?: return null
        val dir = File(base, DIR)
        val names = dir.listFiles()?.filter { it.isFile && it.length() > 0L }?.map { it.name }.orEmpty()
        val f = resolve(names, dir.absolutePath + File.separator) ?: return null
        return Model(null, f[0], f[1], f[2], f[3])
    }

    /** Whether the model can be had: here already, or a Play download away. Answers on the main thread. */
    fun available(done: (Boolean) -> Unit) {
        if (locate() != null) return done(true)
        playKnows?.let { return done(it) }
        val m = manager ?: return done(false).also { playKnows = false }
        runCatching {
            m.getPackStates(listOf(PACK))
                .addOnSuccessListener { states ->
                    val st = states.packStates()[PACK]
                    val ok = st != null && st.status() != AssetPackStatus.UNKNOWN
                    playKnows = ok
                    main.post { done(ok) }
                }
                .addOnFailureListener {
                    // not installed from Play, no Play Store, or a bundle without the pack: the phone's own recognizer
                    playKnows = false
                    main.post { done(false) }
                }
        }.onFailure {
            playKnows = false
            done(false)
        }
    }

    /**
     * Gets the pack onto the phone. [onEvent] gets `{t: dl, v: percent}` while it downloads and `{t: wifi}` when
     * Play waits for the learner's yes (mobile data, or an app update first). [done] gets `ready`, `none` (Play
     * can't deliver it here) or `fail`. Call on the main thread; a second call while one runs joins it.
     */
    fun fetch(activity: Activity?, onEvent: (String) -> Unit, done: (String) -> Unit) {
        if (locate() != null) return done("ready")
        val m = manager ?: return done("none")
        waiting += done
        if (listener != null) return
        asked = false
        val l = AssetPackStateUpdateListener { st -> onState(m, st, activity, onEvent) }
        listener = l
        runCatching {
            m.registerListener(l)
            m.fetch(listOf(PACK))
                .addOnSuccessListener { states -> states.packStates()[PACK]?.let { onState(m, it, activity, onEvent) } }
                .addOnFailureListener { main.post { finish(m, if (playKnows == true) "fail" else "none") } }
        }.onFailure { finish(m, "none") }
    }

    private fun onState(m: AssetPackManager, st: AssetPackState, activity: Activity?, onEvent: (String) -> Unit) {
        if (st.name() != PACK) return
        main.post {
            if (listener == null) return@post
            when (st.status()) {
                AssetPackStatus.PENDING, AssetPackStatus.DOWNLOADING -> {
                    val total = st.totalBytesToDownload()
                    val pct = if (total > 0) (st.bytesDownloaded() * 100 / total).toInt().coerceIn(0, 99) else 0
                    onEvent(JSONObject().put("t", "dl").put("v", pct).toString())
                }
                AssetPackStatus.TRANSFERRING -> onEvent(JSONObject().put("t", "dl").put("v", 99).toString())
                AssetPackStatus.COMPLETED -> finish(m, if (locate() != null) "ready" else "fail")
                AssetPackStatus.WAITING_FOR_WIFI, AssetPackStatus.REQUIRES_USER_CONFIRMATION -> {
                    onEvent(JSONObject().put("t", "wifi").toString())
                    val act = activity
                    if (asked || act == null || act.isFinishing) return@post
                    asked = true
                    runCatching {
                        m.showConfirmationDialog(act).addOnSuccessListener { code ->
                            if (code != Activity.RESULT_OK) main.post { finish(m, "fail") }
                        }
                    }
                }
                AssetPackStatus.FAILED, AssetPackStatus.CANCELED -> finish(m, "fail")
                AssetPackStatus.UNKNOWN -> finish(m, "none")
                else -> Unit
            }
        }
    }

    private fun finish(m: AssetPackManager, result: String) {
        listener?.let { runCatching { m.unregisterListener(it) } }
        listener = null
        if (result == "ready") playKnows = true
        val calls = waiting.toList()
        waiting.clear()
        for (c in calls) c(result)
    }

    companion object {
        const val PACK = "asr_pack"
        private const val DIR = "sherpa/asr"

        /** encoder, decoder, joiner, tokens (int8 preferred) as [prefix]+name, or null when one is missing */
        fun resolve(names: List<String>, prefix: String): List<String>? {
            fun pick(role: String) = names.firstOrNull { it.startsWith(role) && it.endsWith(".int8.onnx") }
                ?: names.firstOrNull { it.startsWith(role) && it.endsWith(".onnx") }
            val enc = pick("encoder") ?: return null
            val dec = pick("decoder") ?: return null
            val join = pick("joiner") ?: return null
            val tok = names.firstOrNull { it == "tokens.txt" } ?: return null
            return listOf(enc, dec, join, tok).map { prefix + it }
        }

        /** Deletes the model copy that builds before v2.0.6 unpacked (and the retired TTS pack). Off the main thread. */
        fun cleanOldCopy(context: Context) {
            runCatching {
                val old = File(context.applicationContext.noBackupFilesDir, "sherpa")
                if (old.exists()) old.deleteRecursively()
            }
        }
    }
}
