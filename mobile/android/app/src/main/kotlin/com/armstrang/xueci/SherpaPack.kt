package com.armstrang.xueci

import android.content.Context
import android.os.StatFs
import org.tukaani.xz.XZInputStream
import java.io.BufferedInputStream
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.util.concurrent.ConcurrentHashMap

/**
 * One-time atomic extractor for bundled `.tar.xz` sherpa-onnx model archives.
 *
 * - Extracts once per install/model-update into `context.noBackupFilesDir/sherpa/<name>/`.
 * - Verifies a SHA-256 stamp (`.ready`) against `assets/sherpa/<name>.sha256`: subsequent app
 *   launches skip extraction completely (<1 ms) and load models directly from disk (`newFromFile`),
 *   which also uses less RAM than copying uncompressed assets out of `AssetManager`.
 * - Checks available free disk space (`StatFs`) before extracting so low-storage phones are never pushed to 0 bytes.
 * - Thread-safe per pack; cleans up temporary folders on failure so partial state is never left behind.
 */
object SherpaPack {
    private const val ASSET_ROOT = "sherpa"
    private const val READY_FILE = ".ready"
    /** Minimum free space required before extracting (~80 MB model + 30 MB system safety margin). */
    private const val MIN_FREE_BYTES = 110L * 1024L * 1024L
    private val locks = ConcurrentHashMap<String, Any>()
    @Volatile private var rootEntries: Set<String>? = null

    private fun rootAssets(context: Context): Set<String> {
        rootEntries?.let { return it }
        val listed = runCatching { context.assets.list(ASSET_ROOT)?.toSet() }.getOrNull().orEmpty()
        rootEntries = listed
        return listed
    }

    /** True when `assets/sherpa/<name>.tar.xz` and `<name>.sha256` are bundled in the APK. */
    fun hasPack(context: Context, name: String): Boolean {
        val entries = rootAssets(context)
        return entries.contains("$name.tar.xz") && entries.contains("$name.sha256")
    }

    private fun hasEnoughSpace(dir: File): Boolean = runCatching {
        val probe = if (dir.exists()) dir else dir.parentFile ?: dir
        StatFs(probe.absolutePath).availableBytes >= MIN_FREE_BYTES
    }.getOrDefault(true)

    /**
     * Ensures `assets/sherpa/<name>.tar.xz` is extracted into `noBackupFilesDir/sherpa/<name>/`
     * matching its bundled `.sha256` stamp and containing every file verified by [validator].
     *
     * Safe to call concurrently from warm-up and foreground worker threads; extraction runs at most
     * once per installed model version. Returns `null` if extraction fails (e.g. storage full).
     */
    fun ensureExtracted(
        context: Context,
        name: String,
        validator: (File) -> Boolean,
    ): File? {
        if (!hasPack(context, name)) return null
        val lock = locks.getOrPut(name) { Any() }
        synchronized(lock) {
            val expectedStamp = readStamp(context, name) ?: return null
            val baseDir = File(context.noBackupFilesDir, ASSET_ROOT)
            val targetDir = File(baseDir, name)
            val readyFile = File(targetDir, READY_FILE)

            // Fast path: already extracted for this exact model version.
            if (targetDir.isDirectory && readyFile.isFile) {
                val curStamp = runCatching { readyFile.readText().trim() }.getOrNull()
                if (curStamp == expectedStamp && validator(targetDir)) {
                    return targetDir
                }
            }

            // Clean up any stale temporary directory before checking free space.
            val tmpDir = File(baseDir, "$name.tmp")
            if (tmpDir.exists()) runCatching { tmpDir.deleteRecursively() }
            if (!hasEnoughSpace(context.noBackupFilesDir)) return null

            // Slow path: extract atomically into <name>.tmp, verify, then swap.
            return try {
                if (!tmpDir.mkdirs()) return null

                context.assets.open("$ASSET_ROOT/$name.tar.xz").use { raw ->
                    XZInputStream(BufferedInputStream(raw, 65536)).use { xz ->
                        extractUstar(xz, tmpDir)
                    }
                }

                if (!validator(tmpDir)) {
                    tmpDir.deleteRecursively()
                    return null
                }
                File(tmpDir, READY_FILE).writeText(expectedStamp)

                if (targetDir.exists() && !targetDir.deleteRecursively()) {
                    tmpDir.deleteRecursively()
                    return null
                }
                if (!tmpDir.renameTo(targetDir)) {
                    // Fallback copy if rename fails across filesystem boundaries.
                    tmpDir.copyRecursively(targetDir, overwrite = true)
                    tmpDir.deleteRecursively()
                }
                if (validator(targetDir)) targetDir else null
            } catch (_: Throwable) {
                runCatching { tmpDir.deleteRecursively() }
                null
            }
        }
    }

    private fun readStamp(context: Context, name: String): String? = runCatching {
        context.assets.open("$ASSET_ROOT/$name.sha256").bufferedReader().use { it.readText().trim() }
    }.getOrNull()?.takeIf { it.isNotEmpty() }

    /** Minimal, zero-dependency POSIX USTAR reader for flat regular-file archives. */
    private fun extractUstar(input: InputStream, destDir: File) {
        val header = ByteArray(512)
        val buf = ByteArray(65536)
        while (true) {
            val n = readFully(input, header, 512)
            if (n < 512 || isZeroBlock(header)) break

            val rawName = readCString(header, 0, 100)
            val prefix = readCString(header, 345, 155)
            val fullName = if (prefix.isNotEmpty()) "$prefix/$rawName" else rawName
            val size = parseOctal(header, 124, 12)
            val typeFlag = header[156].toInt().toChar()

            // Only extract plain flat regular files (no directory traversal).
            val safeName = fullName.substringAfterLast('/').trim()
            val isRegular = typeFlag == '0' || typeFlag == '\u0000'
            val allow = isRegular &&
                safeName.isNotEmpty() &&
                safeName != "." &&
                safeName != ".." &&
                !fullName.contains("..")

            if (allow && size >= 0L) {
                val outFile = File(destDir, safeName)
                FileOutputStream(outFile).use { out ->
                    var rem = size
                    while (rem > 0L) {
                        val toRead = minOf(buf.size.toLong(), rem).toInt()
                        val r = input.read(buf, 0, toRead)
                        if (r <= 0) throw java.io.EOFException("Truncated tar entry: $safeName")
                        out.write(buf, 0, r)
                        rem -= r
                    }
                }
            } else if (size > 0L) {
                skipFully(input, size)
            }

            // Advance past 512-byte padding.
            val pad = ((512L - (size % 512L)) % 512L)
            if (pad > 0L) skipFully(input, pad)
        }
    }

    private fun readFully(input: InputStream, dst: ByteArray, len: Int): Int {
        var off = 0
        while (off < len) {
            val r = input.read(dst, off, len - off)
            if (r <= 0) break
            off += r
        }
        return off
    }

    private fun skipFully(input: InputStream, bytes: Long) {
        var rem = bytes
        val scratch = ByteArray(4096)
        while (rem > 0L) {
            val r = input.read(scratch, 0, minOf(scratch.size.toLong(), rem).toInt())
            if (r <= 0) break
            rem -= r
        }
    }

    private fun isZeroBlock(b: ByteArray): Boolean {
        for (v in b) if (v != 0.toByte()) return false
        return true
    }

    private fun readCString(b: ByteArray, offset: Int, maxLen: Int): String {
        var end = offset
        val limit = offset + maxLen
        while (end < limit && b[end] != 0.toByte()) end++
        return String(b, offset, end - offset, Charsets.UTF_8)
    }

    private fun parseOctal(b: ByteArray, offset: Int, len: Int): Long {
        var res = 0L
        var i = offset
        val end = offset + len
        while (i < end && (b[i] == ' '.code.toByte() || b[i] == 0.toByte())) i++
        while (i < end) {
            val c = b[i].toInt()
            if (c < '0'.code || c > '7'.code) break
            res = (res shl 3) or (c - '0'.code).toLong()
            i++
        }
        return res
    }
}
