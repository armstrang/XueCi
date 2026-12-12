package com.armstrang.xueci

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.google.android.gms.auth.GoogleAuthUtil
import com.google.android.gms.auth.UserRecoverableAuthException
import com.google.android.gms.auth.api.signin.GoogleSignIn
import com.google.android.gms.auth.api.signin.GoogleSignInAccount
import com.google.android.gms.auth.api.signin.GoogleSignInClient
import com.google.android.gms.auth.api.signin.GoogleSignInOptions
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.Scope
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.concurrent.Executors

/**
 * Zero-server Google Drive `appDataFolder` sync using Google Play Services Auth (`drive.appdata`,
 * non-sensitive scope) and direct HTTPS calls to Google Drive REST API v3.
 *
 * - Keeps `huhulingo-sync.huhulingo` (latest) plus 1 rolling backup `huhulingo-prev.huhulingo`
 *   inside the user's hidden personal `appDataFolder`.
 * - Zero heavy Google API client JAR dependencies; gracefully degrades on non-GMS devices or
 *   before the Android OAuth Client ID is registered in Google Cloud Console.
 */
@Suppress("DEPRECATION")
class DriveSync(private val activity: Activity) {
    private val appCtx = activity.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor { r ->
        Thread(r, "xueci-drive-sync").apply { isDaemon = true }
    }
    private val prefs by lazy { appCtx.getSharedPreferences(PREFS, Context.MODE_PRIVATE) }

    private var signInCb: ((Map<String, Any?>) -> Unit)? = null
    private var consentAccount: GoogleSignInAccount? = null

    private fun gmsAvailable(): Boolean = runCatching {
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(appCtx) == ConnectionResult.SUCCESS
    }.getOrDefault(false)

    private fun client(): GoogleSignInClient {
        val gso = GoogleSignInOptions.Builder(GoogleSignInOptions.DEFAULT_SIGN_IN)
            .requestEmail()
            .requestScopes(Scope(DRIVE_APPDATA_SCOPE))
            .build()
        return GoogleSignIn.getClient(activity, gso)
    }

    private fun signedInAccount(): GoogleSignInAccount? {
        if (!gmsAvailable()) return null
        val acc = runCatching { GoogleSignIn.getLastSignedInAccount(appCtx) }.getOrNull() ?: return null
        return if (GoogleSignIn.hasPermissions(acc, Scope(DRIVE_APPDATA_SCOPE))) acc else null
    }

    fun status(): Map<String, Any?> {
        val avail = gmsAvailable()
        val acc = if (avail) signedInAccount() else null
        return mapOf(
            "available" to avail,
            "connected" to (acc != null),
            "email" to (acc?.email ?: ""),
            "lastSyncMs" to prefs.getLong(KEY_LAST_SYNC, 0L),
        )
    }

    fun signIn(reqSignIn: Int, reqConsent: Int, done: (Map<String, Any?>) -> Unit) {
        if (!gmsAvailable()) {
            done(mapOf("ok" to false, "error" to "no_gms"))
            return
        }
        signInCb?.invoke(mapOf("ok" to false, "error" to "cancelled"))
        signInCb = done
        val existing = signedInAccount()
        if (existing != null) {
            verifyTokenAfterSignIn(existing, reqConsent)
            return
        }
        try {
            activity.startActivityForResult(client().signInIntent, reqSignIn)
        } catch (_: Exception) {
            signInCb = null
            done(mapOf("ok" to false, "error" to "error"))
        }
    }

    fun signOut(done: () -> Unit) {
        prefs.edit().remove(KEY_LAST_SYNC).apply()
        if (!gmsAvailable()) {
            done()
            return
        }
        runCatching {
            client().signOut().addOnCompleteListener { main.post { done() } }
        }.onFailure { main.post { done() } }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?, reqSignIn: Int, reqConsent: Int): Boolean {
        if (requestCode == reqSignIn) {
            val task = runCatching { GoogleSignIn.getSignedInAccountFromIntent(data) }.getOrNull()
            if (task == null) {
                finishSignIn(mapOf("ok" to false, "error" to "cancelled"))
                return true
            }
            try {
                val acc = task.getResult(ApiException::class.java)
                if (acc == null) {
                    finishSignIn(mapOf("ok" to false, "error" to "cancelled"))
                } else {
                    verifyTokenAfterSignIn(acc, reqConsent)
                }
            } catch (e: ApiException) {
                val code = when (e.statusCode) {
                    12501 -> "cancelled"
                    10 -> "oauth_unconfigured"
                    7 -> "offline"
                    else -> "error"
                }
                finishSignIn(mapOf("ok" to false, "error" to code))
            } catch (_: Exception) {
                finishSignIn(mapOf("ok" to false, "error" to "error"))
            }
            return true
        }
        if (requestCode == reqConsent) {
            val acc = consentAccount
            consentAccount = null
            if (resultCode == Activity.RESULT_OK && acc != null) {
                finishSignIn(mapOf("ok" to true, "email" to (acc.email ?: "")))
            } else {
                finishSignIn(mapOf("ok" to false, "error" to "cancelled"))
            }
            return true
        }
        return false
    }

    private fun verifyTokenAfterSignIn(acc: GoogleSignInAccount, reqConsent: Int) {
        val androidAccount = acc.account
        if (androidAccount == null) {
            finishSignIn(mapOf("ok" to false, "error" to "auth_needed"))
            return
        }
        io.execute {
            try {
                GoogleAuthUtil.getToken(appCtx, androidAccount, OAUTH_SCOPE)
                main.post { finishSignIn(mapOf("ok" to true, "email" to (acc.email ?: ""))) }
            } catch (e: UserRecoverableAuthException) {
                val intent = e.intent
                main.post {
                    if (intent != null) {
                        consentAccount = acc
                        try {
                            activity.startActivityForResult(intent, reqConsent)
                        } catch (_: Exception) {
                            consentAccount = null
                            finishSignIn(mapOf("ok" to false, "error" to "auth_needed"))
                        }
                    } else {
                        finishSignIn(mapOf("ok" to false, "error" to "auth_needed"))
                    }
                }
            } catch (_: IOException) {
                main.post { finishSignIn(mapOf("ok" to false, "error" to "offline")) }
            } catch (_: Exception) {
                main.post { finishSignIn(mapOf("ok" to false, "error" to "oauth_unconfigured")) }
            }
        }
    }

    private fun finishSignIn(res: Map<String, Any?>) {
        val cb = signInCb ?: return
        signInCb = null
        cb(res)
    }

    fun download(done: (Map<String, Any?>) -> Unit) {
        val acc = signedInAccount()
        val androidAccount = acc?.account
        if (androidAccount == null) {
            done(mapOf("error" to "auth_needed"))
            return
        }
        io.execute {
            val res = withToken(androidAccount) { token ->
                // the previous copy when the main one is missing (an upload that stopped half-way in v2.0.7 and
                // earlier could leave only the previous copy)
                val id = findFileId(token, PRIMARY_NAME) ?: findFileId(token, PREV_NAME)
                if (id == null) {
                    mapOf("bytes" to null)
                } else {
                    val bytes = downloadMedia(token, id)
                    mapOf("bytes" to bytes)
                }
            }
            main.post { done(res) }
        }
    }

    fun upload(bytes: ByteArray, done: (Map<String, Any?>) -> Unit) {
        val acc = signedInAccount()
        val androidAccount = acc?.account
        if (androidAccount == null) {
            done(mapOf("ok" to false, "error" to "auth_needed"))
            return
        }
        io.execute {
            val res = withToken(androidAccount) { token ->
                // Upload first, then rotate: the old copy is only touched once the new one is safely in Drive, so a
                // dropped connection never leaves the account without a main copy. The copy the new one replaces
                // becomes huhulingo-prev.huhulingo, so one previous backup always exists.
                val newId = uploadMultipart(token, PRIMARY_NAME, bytes)
                // the upload is done: a failed rotation only leaves an extra copy (the newest is always read), so it
                // never turns this sync into a failure. Without the new file's id nothing is rotated.
                if (newId.isNotEmpty()) runCatching {
                    val older = findFileIds(token, PRIMARY_NAME).filter { it != newId }
                    if (older.isNotEmpty()) {
                        for (prevId in findFileIds(token, PREV_NAME)) runCatching { deleteFile(token, prevId) }
                        runCatching { renameFile(token, older[0], PREV_NAME) }
                        // copies left by earlier rotations that stopped half-way
                        for (extra in older.drop(1)) runCatching { deleteFile(token, extra) }
                    }
                }
                val now = System.currentTimeMillis()
                prefs.edit().putLong(KEY_LAST_SYNC, now).apply()
                mapOf("ok" to true, "syncedAt" to now)
            }
            main.post { done(res) }
        }
    }

    private fun withToken(
        androidAccount: android.accounts.Account,
        block: (String) -> Map<String, Any?>,
    ): Map<String, Any?> {
        var token: String? = null
        for (attempt in 0..1) {
            try {
                token = GoogleAuthUtil.getToken(appCtx, androidAccount, OAUTH_SCOPE)
                return block(token)
            } catch (_: HttpUnauthorizedException) {
                val bad = token
                if (bad != null) runCatching { GoogleAuthUtil.clearToken(appCtx, bad) }
                if (attempt == 1) return mapOf("ok" to false, "error" to "auth_needed")
            } catch (_: UserRecoverableAuthException) {
                return mapOf("ok" to false, "error" to "auth_needed")
            } catch (_: IOException) {
                return mapOf("ok" to false, "error" to "offline")
            } catch (_: Exception) {
                return mapOf("ok" to false, "error" to "error")
            }
        }
        return mapOf("ok" to false, "error" to "error")
    }

    /** the newest file called [name] in the app's Drive folder, or null */
    private fun findFileId(token: String, name: String): String? = findFileIds(token, name, 1).firstOrNull()

    /** the files called [name] in the app's Drive folder, newest first */
    private fun findFileIds(token: String, name: String, max: Int = 10): List<String> {
        val q = URLEncoder.encode("name='$name' and trashed=false", "UTF-8")
        val url = URL("https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&q=$q&fields=files(id,modifiedTime)&orderBy=modifiedTime%20desc&pageSize=$max")
        val conn = openConn(url, "GET", token)
        try {
            val code = conn.responseCode
            if (code == 401) throw HttpUnauthorizedException()
            if (code !in 200..299) throw IOException("Drive list HTTP $code")
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            val files = JSONObject(body).optJSONArray("files") ?: return emptyList()
            val out = ArrayList<String>(files.length())
            for (i in 0 until files.length()) {
                val id = files.getJSONObject(i).optString("id")
                if (id.isNotEmpty()) out.add(id)
            }
            return out
        } finally {
            conn.disconnect()
        }
    }

    private fun downloadMedia(token: String, fileId: String): ByteArray {
        val url = URL("https://www.googleapis.com/drive/v3/files/$fileId?alt=media")
        val conn = openConn(url, "GET", token)
        try {
            val code = conn.responseCode
            if (code == 401) throw HttpUnauthorizedException()
            if (code !in 200..299) throw IOException("Drive download HTTP $code")
            return conn.inputStream.use { input ->
                val out = ByteArrayOutputStream()
                val buf = ByteArray(16384)
                var total = 0
                while (true) {
                    val r = input.read(buf)
                    if (r <= 0) break
                    total += r
                    if (total > MAX_BYTES) throw IOException("Backup exceeds 16 MB limit")
                    out.write(buf, 0, r)
                }
                out.toByteArray()
            }
        } finally {
            conn.disconnect()
        }
    }

    private fun deleteFile(token: String, fileId: String) {
        val conn = openConn(URL("https://www.googleapis.com/drive/v3/files/$fileId"), "DELETE", token)
        try {
            val code = conn.responseCode
            if (code == 401) throw HttpUnauthorizedException()
        } finally {
            conn.disconnect()
        }
    }

    private fun renameFile(token: String, fileId: String, newName: String) {
        val conn = openConn(URL("https://www.googleapis.com/drive/v3/files/$fileId"), "PATCH", token)
        conn.doOutput = true
        conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8")
        try {
            val payload = JSONObject().put("name", newName).toString().toByteArray(Charsets.UTF_8)
            conn.outputStream.use { it.write(payload) }
            val code = conn.responseCode
            if (code == 401) throw HttpUnauthorizedException()
        } finally {
            conn.disconnect()
        }
    }

    /** uploads a new file called [name] and returns its id (empty when Drive did not say) */
    private fun uploadMultipart(token: String, name: String, bytes: ByteArray): String {
        val boundary = "huhulingo_sync_${System.currentTimeMillis()}"
        val url = URL("https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,modifiedTime")
        val conn = openConn(url, "POST", token)
        conn.doOutput = true
        conn.setRequestProperty("Content-Type", "multipart/related; boundary=$boundary")
        try {
            val meta = JSONObject()
                .put("name", name)
                .put("parents", org.json.JSONArray().put("appDataFolder"))
                .toString()
            conn.outputStream.use { out ->
                out.write("--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n".toByteArray(Charsets.UTF_8))
                out.write("--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n".toByteArray(Charsets.UTF_8))
                out.write(bytes)
                out.write("\r\n--$boundary--\r\n".toByteArray(Charsets.UTF_8))
                out.flush()
            }
            val code = conn.responseCode
            if (code == 401) throw HttpUnauthorizedException()
            if (code !in 200..299) throw IOException("Drive upload HTTP $code")
            val body = runCatching { conn.inputStream.bufferedReader().use { it.readText() } }.getOrDefault("")
            return runCatching { JSONObject(body).optString("id") }.getOrDefault("")
        } finally {
            conn.disconnect()
        }
    }

    private fun openConn(url: URL, method: String, token: String): HttpURLConnection =
        (url.openConnection() as HttpURLConnection).apply {
            requestMethod = method
            connectTimeout = 15000
            readTimeout = 25000
            setRequestProperty("Authorization", "Bearer $token")
            setRequestProperty("User-Agent", "HuhuChinese-Android/2.0")
        }

    fun release() {
        signInCb = null
        consentAccount = null
        io.shutdownNow()
    }

    private class HttpUnauthorizedException : Exception()

    companion object {
        private const val PREFS = "drive_sync"
        private const val KEY_LAST_SYNC = "last_sync_ms"
        private const val DRIVE_APPDATA_SCOPE = "https://www.googleapis.com/auth/drive.appdata"
        private const val OAUTH_SCOPE = "oauth2:$DRIVE_APPDATA_SCOPE"
        private const val PRIMARY_NAME = "huhulingo-sync.huhulingo"
        private const val PREV_NAME = "huhulingo-prev.huhulingo"
        private const val MAX_BYTES = 16 * 1024 * 1024
    }
}
