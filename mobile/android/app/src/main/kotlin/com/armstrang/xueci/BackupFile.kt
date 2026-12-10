package com.armstrang.xueci

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Native Android file backup/restore helper using Storage Access Framework (SAF) + FileProvider:
 * - [save]: opens Android's system "Save As" picker (`ACTION_CREATE_DOCUMENT`) so the user can save
 *   a `.huhulingo` file anywhere (Downloads, Google Drive, OneDrive, SD card) with zero storage permissions.
 * - [pick]: opens Android's system file picker (`ACTION_OPEN_DOCUMENT`) accepting `.huhulingo`, `.xueci`, `.txt`, `.json`.
 * - [share]: writes a temporary file into `cache/share/` (already exposed by `file_paths.xml`) and opens the share sheet.
 * - [readUri]: safely reads up to 16 MB from any `content://` or `file://` URI (also supports "Open with Huhu Chinese").
 */
class BackupFile(private val activity: Activity) {
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xueci-backup-file").apply { isDaemon = true }
    }

    private var pendingSaveBytes: ByteArray? = null
    private var pendingSaveDone: ((Boolean) -> Unit)? = null
    private var pendingPickDone: ((ByteArray?) -> Unit)? = null

    fun save(filename: String, bytes: ByteArray, reqCode: Int, done: (Boolean) -> Unit) {
        pendingSaveDone?.invoke(false)
        pendingSaveBytes = bytes
        pendingSaveDone = done
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, filename)
        }
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, reqCode)
        } catch (_: ActivityNotFoundException) {
            pendingSaveBytes = null
            pendingSaveDone = null
            done(false)
        }
    }

    fun pick(reqCode: Int, done: (ByteArray?) -> Unit) {
        pendingPickDone?.invoke(null)
        pendingPickDone = done
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, reqCode)
        } catch (_: ActivityNotFoundException) {
            pendingPickDone = null
            done(null)
        }
    }

    fun share(filename: String, bytes: ByteArray, subject: String): Boolean {
        return try {
            val dir = File(activity.cacheDir, "share")
            if (!dir.isDirectory && !dir.mkdirs()) return false
            // Clean up older temporary backup files before writing the fresh one.
            dir.listFiles()?.forEach { f ->
                if (f.isFile && f.name.endsWith(".huhulingo")) runCatching { f.delete() }
            }
            val safeName = filename.replace(Regex("[^A-Za-z0-9._-]"), "_")
            val file = File(dir, if (safeName.endsWith(".huhulingo")) safeName else "$safeName.huhulingo")
            file.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.files", file)
            val send = Intent(Intent.ACTION_SEND).apply {
                type = "application/octet-stream"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, subject)
                putExtra(Intent.EXTRA_TEXT, subject)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(Intent.createChooser(send, null))
            true
        } catch (_: Exception) {
            false
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?, reqSave: Int, reqPick: Int): Boolean {
        if (requestCode == reqSave) {
            val bytes = pendingSaveBytes
            val cb = pendingSaveDone
            pendingSaveBytes = null
            pendingSaveDone = null
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri == null || bytes == null) {
                cb?.invoke(false)
                return true
            }
            io.execute {
                val ok = runCatching {
                    activity.contentResolver.openOutputStream(uri, "wt")?.use { out ->
                        out.write(bytes)
                        out.flush()
                    } != null
                }.getOrDefault(false)
                main.post { cb?.invoke(ok) }
            }
            return true
        }
        if (requestCode == reqPick) {
            val cb = pendingPickDone
            pendingPickDone = null
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri == null) {
                cb?.invoke(null)
                return true
            }
            io.execute {
                val bytes = readUri(activity, uri)
                main.post { cb?.invoke(bytes) }
            }
            return true
        }
        return false
    }

    fun release() {
        pendingSaveBytes = null
        pendingSaveDone = null
        pendingPickDone = null
        io.shutdownNow()
    }

    companion object {
        private const val MAX_BYTES = 16 * 1024 * 1024

        fun readUri(context: Context, uri: Uri): ByteArray? = runCatching {
            context.contentResolver.openInputStream(uri)?.use { input ->
                val out = ByteArrayOutputStream()
                val buf = ByteArray(16384)
                var total = 0
                while (true) {
                    val r = input.read(buf)
                    if (r <= 0) break
                    total += r
                    if (total > MAX_BYTES) return null
                    out.write(buf, 0, r)
                }
                out.toByteArray()
            }
        }.getOrNull()
    }
}
