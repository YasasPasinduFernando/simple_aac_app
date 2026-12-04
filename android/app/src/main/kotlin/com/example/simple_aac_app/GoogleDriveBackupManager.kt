package com.example.simple_aac_app

import android.accounts.Account
import android.accounts.AccountManager
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.Scope
import com.google.android.gms.tasks.Tasks
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Genuine account-based Google Drive REST API v3 backup & restore manager
 * using the minimal `drive.appdata` scope and private `appDataFolder`.
 *
 * Security & privacy:
 * - Access tokens are never logged or sent across MethodChannel.
 * - Large ZIP files are streamed in bounded chunks directly from/to local Files.
 */
class GoogleDriveBackupManager(
    private val activity: Activity
) : EventChannel.StreamHandler {

    companion object {
        const val DRIVE_APPDATA_SCOPE = "https://www.googleapis.com/auth/drive.appdata"
        const val REQUEST_CODE_CHOOSE_ACCOUNT = 9487
        const val REQUEST_CODE_AUTHORIZE_DRIVE = 9488
        const val MAX_BACKUP_BYTES = 250L * 1024L * 1024L
        private const val UPLOAD_CHUNK_BYTES = 256 * 1024 // 256 KiB (Drive resumable alignment)
        private const val DOWNLOAD_CHUNK_BYTES = 64 * 1024
        private const val MAX_RETAINED_BACKUPS = 2
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()
    private var eventSink: EventChannel.EventSink? = null

    private var pendingAccountResult: MethodChannel.Result? = null
    private var pendingAuthResult: MethodChannel.Result? = null
    private val cancelRequested = AtomicBoolean(false)

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun emitEvent(type: String, data: Map<String, Any?> = emptyMap()) {
        mainHandler.post {
            val payload = HashMap<String, Any?>(data)
            payload["type"] = type
            eventSink?.success(payload)
        }
    }

    fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkEnvironment" -> result.success(checkEnvironment())
            "chooseGoogleAccount" -> chooseGoogleAccount(result)
            "authorizeDriveAppData" -> {
                val email = call.argument<String>("email")
                if (email.isNullOrBlank()) {
                    result.success(mapOf("status" to "error", "code" to "NO_ACCOUNT"))
                    return
                }
                authorizeDriveAppData(email, result)
            }
            "disconnectAccount" -> {
                val email = call.argument<String>("email") ?: ""
                disconnectAccount(email, result)
            }
            "listCloudBackups" -> {
                val email = call.argument<String>("email") ?: ""
                if (email.isBlank()) {
                    result.success(mapOf("status" to "error", "code" to "NO_ACCOUNT"))
                    return
                }
                listCloudBackups(email, result)
            }
            "uploadBackup" -> {
                val email = call.argument<String>("email") ?: ""
                val filePath = call.argument<String>("filePath") ?: ""
                val fileName = call.argument<String>("fileName") ?: ""
                val cardCount = call.argument<Int>("cardCount") ?: 0
                val folderCount = call.argument<Int>("folderCount") ?: 0
                if (email.isBlank() || filePath.isBlank() || fileName.isBlank()) {
                    result.success(mapOf("status" to "error", "code" to "INVALID_ARGS"))
                    return
                }
                uploadBackup(email, filePath, fileName, cardCount, folderCount, result)
            }
            "downloadBackup" -> {
                val email = call.argument<String>("email") ?: ""
                val fileId = call.argument<String>("fileId") ?: ""
                val expectedSize = (call.argument<Number>("expectedSizeBytes"))?.toLong() ?: -1L
                val expectedMd5 = call.argument<String>("expectedMd5")
                if (email.isBlank() || fileId.isBlank()) {
                    result.success(mapOf("status" to "error", "code" to "INVALID_ARGS"))
                    return
                }
                downloadBackup(email, fileId, expectedSize, expectedMd5, result)
            }
            "cancelActiveTransfer" -> {
                cancelRequested.set(true)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun isNetworkConnected(): Boolean {
        return try {
            val cm = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val net = cm.activeNetwork ?: return false
                val caps = cm.getNetworkCapabilities(net) ?: return false
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            } else {
                @Suppress("DEPRECATION")
                cm.activeNetworkInfo?.isConnected == true
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun checkEnvironment(): Map<String, Any> {
        val gmsStatus = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity)
        return mapOf(
            "hasGms" to (gmsStatus == ConnectionResult.SUCCESS),
            "isOnline" to isNetworkConnected(),
            "sdkInt" to Build.VERSION.SDK_INT
        )
    }

    private fun chooseGoogleAccount(result: MethodChannel.Result) {
        if (pendingAccountResult != null) {
            result.success(mapOf("status" to "error", "code" to "BUSY"))
            return
        }
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                AccountManager.newChooseAccountIntent(
                    null,
                    null,
                    arrayOf("com.google"),
                    null,
                    null,
                    null,
                    null
                )
            } else {
                @Suppress("DEPRECATION")
                AccountManager.newChooseAccountIntent(
                    null,
                    null,
                    arrayOf("com.google"),
                    false,
                    null,
                    null,
                    null,
                    null
                )
            }
            pendingAccountResult = result
            activity.startActivityForResult(intent, REQUEST_CODE_CHOOSE_ACCOUNT)
        } catch (_: ActivityNotFoundException) {
            pendingAccountResult = null
            result.success(mapOf("status" to "error", "code" to "NO_ACCOUNT_PICKER"))
        } catch (_: Exception) {
            pendingAccountResult = null
            result.success(mapOf("status" to "error", "code" to "ACCOUNT_PICKER_FAILED"))
        }
    }

    private fun authorizeDriveAppData(email: String, result: MethodChannel.Result) {
        val gmsStatus = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity)
        if (gmsStatus != ConnectionResult.SUCCESS) {
            result.success(mapOf("status" to "error", "code" to "GMS_UNAVAILABLE"))
            return
        }
        val request = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(Scope(DRIVE_APPDATA_SCOPE)))
            .setAccount(Account(email, "com.google"))
            .build()

        Identity.getAuthorizationClient(activity)
            .authorize(request)
            .addOnSuccessListener { authResult ->
                if (authResult.hasResolution()) {
                    val pendingIntent = authResult.pendingIntent
                    if (pendingIntent == null) {
                        result.success(mapOf("status" to "error", "code" to "AUTH_FAILED"))
                        return@addOnSuccessListener
                    }
                    try {
                        pendingAuthResult = result
                        activity.startIntentSenderForResult(
                            pendingIntent.intentSender,
                            REQUEST_CODE_AUTHORIZE_DRIVE,
                            null,
                            0,
                            0,
                            0,
                            null
                        )
                    } catch (_: Exception) {
                        pendingAuthResult = null
                        result.success(mapOf("status" to "error", "code" to "AUTH_FAILED"))
                    }
                } else if (!authResult.accessToken.isNullOrBlank()) {
                    result.success(mapOf("status" to "authorized"))
                } else {
                    result.success(mapOf("status" to "error", "code" to "AUTH_FAILED"))
                }
            }
            .addOnFailureListener { e ->
                result.success(mapOf("status" to "error", "code" to mapAuthExceptionCode(e)))
            }
    }

    private fun mapAuthExceptionCode(e: Exception): String {
        val code = (e as? ApiException)?.statusCode
        return when (code) {
            10, 12500 -> "OAUTH_NOT_CONFIGURED"
            12501 -> "CANCELLED"
            7 -> "NETWORK_UNAVAILABLE"
            16, 4, 8 -> "AUTH_EXPIRED"
            else -> "AUTH_FAILED"
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == REQUEST_CODE_CHOOSE_ACCOUNT) {
            val pending = pendingAccountResult
            pendingAccountResult = null
            if (pending == null) return true
            if (resultCode != Activity.RESULT_OK || data == null) {
                pending.success(mapOf("status" to "cancelled"))
                return true
            }
            val accountName = data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME)
            if (accountName.isNullOrBlank()) {
                pending.success(mapOf("status" to "cancelled"))
            } else {
                pending.success(mapOf("status" to "selected", "email" to accountName))
            }
            return true
        }
        if (requestCode == REQUEST_CODE_AUTHORIZE_DRIVE) {
            val pending = pendingAuthResult
            pendingAuthResult = null
            if (pending == null) return true
            if (resultCode != Activity.RESULT_OK || data == null) {
                pending.success(mapOf("status" to "cancelled"))
                return true
            }
            try {
                val authResult = Identity.getAuthorizationClient(activity)
                    .getAuthorizationResultFromIntent(data)
                if (!authResult.accessToken.isNullOrBlank()) {
                    pending.success(mapOf("status" to "authorized"))
                } else {
                    pending.success(mapOf("status" to "error", "code" to "AUTH_DENIED"))
                }
            } catch (e: Exception) {
                pending.success(mapOf("status" to "error", "code" to mapAuthExceptionCode(e)))
            }
            return true
        }
        return false
    }

    private fun disconnectAccount(email: String, result: MethodChannel.Result) {
        executor.execute {
            try {
                if (email.isNotBlank() && isNetworkConnected()) {
                    val authClient = Identity.getAuthorizationClient(activity)
                    val authRes = Tasks.await(
                        authClient.authorize(
                            AuthorizationRequest.builder()
                                .setRequestedScopes(listOf(Scope(DRIVE_APPDATA_SCOPE)))
                                .setAccount(Account(email, "com.google"))
                                .build()
                        )
                    )
                    val token = authRes.accessToken
                    if (!token.isNullOrBlank()) {
                        val url = URL("https://oauth2.googleapis.com/revoke")
                        val conn = (url.openConnection() as HttpURLConnection).apply {
                            requestMethod = "POST"
                            doOutput = true
                            connectTimeout = 8_000
                            readTimeout = 8_000
                            setRequestProperty("Content-Type", "application/x-www-form-urlencoded")
                        }
                        try {
                            val body = "token=${URLEncoder.encode(token, "UTF-8")}"
                            conn.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
                            conn.responseCode
                        } finally {
                            conn.disconnect()
                        }
                    }
                }
            } catch (_: Exception) {
                // Best-effort revocation; local account link is always cleared
            } finally {
                mainHandler.post { result.success(true) }
            }
        }
    }

    private class AuthResolutionRequiredException(val code: String) : Exception(code)

    private fun acquireAccessTokenSync(email: String): String {
        val gmsStatus = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity)
        if (gmsStatus != ConnectionResult.SUCCESS) {
            throw AuthResolutionRequiredException("GMS_UNAVAILABLE")
        }
        if (!isNetworkConnected()) {
            throw AuthResolutionRequiredException("NETWORK_UNAVAILABLE")
        }
        val req = AuthorizationRequest.builder()
            .setRequestedScopes(listOf(Scope(DRIVE_APPDATA_SCOPE)))
            .setAccount(Account(email, "com.google"))
            .build()
        val authRes = try {
            Tasks.await(Identity.getAuthorizationClient(activity).authorize(req))
        } catch (e: Exception) {
            val cause = e.cause as? Exception ?: e
            throw AuthResolutionRequiredException(mapAuthExceptionCode(cause))
        }
        if (authRes.hasResolution() || authRes.accessToken.isNullOrBlank()) {
            throw AuthResolutionRequiredException("AUTH_EXPIRED")
        }
        return authRes.accessToken!!
    }

    private fun listCloudBackups(email: String, result: MethodChannel.Result) {
        executor.execute {
            try {
                val token = acquireAccessTokenSync(email)
                val files = fetchBackupFilesSync(token)
                mainHandler.post {
                    result.success(mapOf("status" to "ok", "files" to files))
                }
            } catch (e: AuthResolutionRequiredException) {
                mainHandler.post {
                    result.success(mapOf("status" to "error", "code" to e.code))
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.success(mapOf("status" to "error", "code" to classifyHttpOrIoError(e)))
                }
            }
        }
    }

    private fun fetchBackupFilesSync(token: String): List<Map<String, Any?>> {
        val q = URLEncoder.encode("trashed = false", "UTF-8")
        val fields = URLEncoder.encode(
            "files(id,name,size,md5Checksum,createdTime,modifiedTime,appProperties)",
            "UTF-8"
        )
        val url = URL(
            "https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&q=$q&orderBy=createdTime%20desc&pageSize=20&fields=$fields"
        )
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 15_000
            readTimeout = 20_000
            setRequestProperty("Authorization", "Bearer $token")
        }
        try {
            val code = conn.responseCode
            if (code == 401 || code == 403) {
                throw AuthResolutionRequiredException(if (code == 401) "AUTH_EXPIRED" else "AUTH_DENIED")
            }
            if (code !in 200..299) {
                throw IOException("HTTP_$code")
            }
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            val json = JSONObject(body)
            val arr = json.optJSONArray("files") ?: JSONArray()
            val list = ArrayList<Map<String, Any?>>()
            for (i in 0 until arr.length()) {
                val f = arr.getJSONObject(i)
                val name = f.optString("name", "")
                if (!name.endsWith(".zip", ignoreCase = true)) continue
                val props = f.optJSONObject("appProperties")
                list.add(
                    mapOf(
                        "id" to f.optString("id", ""),
                        "name" to name,
                        "sizeBytes" to (f.optString("size", "0").toLongOrNull() ?: 0L),
                        "md5Checksum" to f.optString("md5Checksum", ""),
                        "createdTime" to f.optString("createdTime", ""),
                        "modifiedTime" to f.optString("modifiedTime", ""),
                        "cardCount" to (props?.optString("cardCount")?.toIntOrNull() ?: 0),
                        "folderCount" to (props?.optString("folderCount")?.toIntOrNull() ?: 0)
                    )
                )
            }
            return list
        } finally {
            conn.disconnect()
        }
    }

    private fun checkCloudQuotaSync(token: String, neededBytes: Long) {
        val url = URL("https://www.googleapis.com/drive/v3/about?fields=storageQuota")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 15_000
            readTimeout = 15_000
            setRequestProperty("Authorization", "Bearer $token")
        }
        try {
            if (conn.responseCode !in 200..299) return
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            val quota = JSONObject(body).optJSONObject("storageQuota") ?: return
            val limit = quota.optString("limit", "-1").toLongOrNull() ?: -1L
            val usage = quota.optString("usage", "0").toLongOrNull() ?: 0L
            if (limit > 0L && (limit - usage) < neededBytes) {
                throw AuthResolutionRequiredException("INSUFFICIENT_CLOUD_STORAGE")
            }
        } finally {
            conn.disconnect()
        }
    }

    private fun md5Hex(file: File): String {
        val md = MessageDigest.getInstance("MD5")
        BufferedInputStream(FileInputStream(file)).use { input ->
            val buf = ByteArray(64 * 1024)
            while (true) {
                val read = input.read(buf)
                if (read == -1) break
                md.update(buf, 0, read)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }

    private fun uploadBackup(
        email: String,
        filePath: String,
        fileName: String,
        cardCount: Int,
        folderCount: Int,
        result: MethodChannel.Result
    ) {
        cancelRequested.set(false)
        executor.execute {
            try {
                val file = File(filePath)
                if (!file.exists() || file.length() <= 0L) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_MISSING")) }
                    return@execute
                }
                val totalBytes = file.length()
                if (totalBytes > MAX_BACKUP_BYTES) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_TOO_LARGE")) }
                    return@execute
                }

                val token = acquireAccessTokenSync(email)
                checkCloudQuotaSync(token, totalBytes)
                val localMd5 = md5Hex(file)

                val metaJson = JSONObject().apply {
                    put("name", fileName)
                    put("parents", JSONArray().put("appDataFolder"))
                    put(
                        "appProperties",
                        JSONObject().apply {
                            put("app", "simple_aac")
                            put("cardCount", cardCount.toString())
                            put("folderCount", folderCount.toString())
                        }
                    )
                }.toString()

                val initUrl = URL(
                    "https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id,name,size,md5Checksum,createdTime,modifiedTime"
                )
                val initConn = (initUrl.openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    doOutput = true
                    connectTimeout = 15_000
                    readTimeout = 20_000
                    setRequestProperty("Authorization", "Bearer $token")
                    setRequestProperty("Content-Type", "application/json; charset=UTF-8")
                    setRequestProperty("X-Upload-Content-Type", "application/zip")
                    setRequestProperty("X-Upload-Content-Length", totalBytes.toString())
                }
                val sessionUri: String
                try {
                    initConn.outputStream.use { it.write(metaJson.toByteArray(Charsets.UTF_8)) }
                    val initCode = initConn.responseCode
                    if (initCode == 401 || initCode == 403) {
                        val err = initConn.errorStream?.bufferedReader()?.use { it.readText() } ?: ""
                        if (err.contains("storageQuotaExceeded", ignoreCase = true)) {
                            throw AuthResolutionRequiredException("INSUFFICIENT_CLOUD_STORAGE")
                        }
                        throw AuthResolutionRequiredException(if (initCode == 401) "AUTH_EXPIRED" else "AUTH_DENIED")
                    }
                    if (initCode !in 200..299) {
                        throw IOException("HTTP_$initCode")
                    }
                    sessionUri = initConn.getHeaderField("Location")
                        ?: throw IOException("MISSING_UPLOAD_SESSION")
                } finally {
                    initConn.disconnect()
                }

                var offset = 0L
                var responseJson: JSONObject? = null
                BufferedInputStream(FileInputStream(file)).use { input ->
                    val chunkBuf = ByteArray(UPLOAD_CHUNK_BYTES)
                    while (offset < totalBytes) {
                        if (cancelRequested.get()) {
                            mainHandler.post { result.success(mapOf("status" to "cancelled")) }
                            return@execute
                        }
                        var chunkRead = 0
                        while (chunkRead < UPLOAD_CHUNK_BYTES) {
                            val r = input.read(chunkBuf, chunkRead, UPLOAD_CHUNK_BYTES - chunkRead)
                            if (r == -1) break
                            chunkRead += r
                        }
                        if (chunkRead <= 0) break

                        val endByte = offset + chunkRead - 1
                        val putConn = (URL(sessionUri).openConnection() as HttpURLConnection).apply {
                            requestMethod = "PUT"
                            doOutput = true
                            connectTimeout = 20_000
                            readTimeout = 60_000
                            setFixedLengthStreamingMode(chunkRead)
                            setRequestProperty("Content-Type", "application/zip")
                            setRequestProperty("Content-Range", "bytes $offset-$endByte/$totalBytes")
                        }
                        try {
                            putConn.outputStream.use { out ->
                                out.write(chunkBuf, 0, chunkRead)
                                out.flush()
                            }
                            val putCode = putConn.responseCode
                            if (putCode == 308) {
                                offset += chunkRead
                                emitEvent(
                                    "uploadProgress",
                                    mapOf("bytesTransferred" to offset, "totalBytes" to totalBytes)
                                )
                            } else if (putCode in 200..299) {
                                offset += chunkRead
                                emitEvent(
                                    "uploadProgress",
                                    mapOf("bytesTransferred" to offset, "totalBytes" to totalBytes)
                                )
                                val body = putConn.inputStream.bufferedReader().use { it.readText() }
                                responseJson = JSONObject(body)
                            } else if (putCode == 403 || putCode == 507) {
                                val err = putConn.errorStream?.bufferedReader()?.use { it.readText() } ?: ""
                                if (err.contains("storageQuotaExceeded", ignoreCase = true) || putCode == 507) {
                                    throw AuthResolutionRequiredException("INSUFFICIENT_CLOUD_STORAGE")
                                }
                                throw IOException("HTTP_$putCode")
                            } else {
                                throw IOException("HTTP_$putCode")
                            }
                        } finally {
                            putConn.disconnect()
                        }
                    }
                }

                val uploaded = responseJson ?: throw IOException("EMPTY_UPLOAD_RESPONSE")
                val remoteId = uploaded.optString("id", "")
                val remoteSize = uploaded.optString("size", "0").toLongOrNull() ?: 0L
                val remoteMd5 = uploaded.optString("md5Checksum", "")
                if (remoteId.isBlank() || remoteSize != totalBytes ||
                    (remoteMd5.isNotBlank() && !remoteMd5.equals(localMd5, ignoreCase = true))
                ) {
                    throw AuthResolutionRequiredException("UPLOAD_VERIFICATION_FAILED")
                }

                // Safe retention: only prune older backups beyond latest MAX_RETAINED_BACKUPS
                // AFTER the new backup has been remotely verified.
                pruneOldBackupsBestEffort(token, keepLatestId = remoteId)

                mainHandler.post {
                    result.success(
                        mapOf(
                            "status" to "uploaded",
                            "id" to remoteId,
                            "name" to uploaded.optString("name", fileName),
                            "sizeBytes" to remoteSize,
                            "md5Checksum" to remoteMd5,
                            "modifiedTime" to uploaded.optString("modifiedTime", "")
                        )
                    )
                }
            } catch (e: AuthResolutionRequiredException) {
                mainHandler.post { result.success(mapOf("status" to "error", "code" to e.code)) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.success(mapOf("status" to "error", "code" to classifyHttpOrIoError(e)))
                }
            }
        }
    }

    private fun pruneOldBackupsBestEffort(token: String, keepLatestId: String) {
        try {
            val all = fetchBackupFilesSync(token)
            if (all.size <= MAX_RETAINED_BACKUPS) return
            var kept = 0
            for (item in all) {
                val id = item["id"]?.toString() ?: continue
                if (id == keepLatestId || kept < MAX_RETAINED_BACKUPS) {
                    kept++
                    continue
                }
                val delUrl = URL("https://www.googleapis.com/drive/v3/files/$id")
                val delConn = (delUrl.openConnection() as HttpURLConnection).apply {
                    requestMethod = "DELETE"
                    connectTimeout = 10_000
                    readTimeout = 10_000
                    setRequestProperty("Authorization", "Bearer $token")
                }
                try {
                    delConn.responseCode
                } finally {
                    delConn.disconnect()
                }
            }
        } catch (_: Exception) {
            // Retention cleanup is best-effort; never fail a verified backup because of pruning
        }
    }

    private fun downloadBackup(
        email: String,
        fileId: String,
        expectedSize: Long,
        expectedMd5: String?,
        result: MethodChannel.Result
    ) {
        cancelRequested.set(false)
        executor.execute {
            var stagedFile: File? = null
            try {
                if (expectedSize > MAX_BACKUP_BYTES) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_TOO_LARGE")) }
                    return@execute
                }
                val stagingDir = File(activity.cacheDir, "drive_cloud_staging")
                if (!stagingDir.exists()) {
                    stagingDir.mkdirs()
                }
                val availableBytes = try {
                    StatFs(stagingDir.absolutePath).availableBytes
                } catch (_: Exception) {
                    -1L
                }
                if (availableBytes > 0L && expectedSize > 0L &&
                    availableBytes < expectedSize + (4L * 1024L * 1024L)
                ) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "INSUFFICIENT_DEVICE_STORAGE")) }
                    return@execute
                }

                val token = acquireAccessTokenSync(email)
                val outFile = File(stagingDir, "cloud_backup_${System.currentTimeMillis()}.zip")
                stagedFile = outFile

                val url = URL("https://www.googleapis.com/drive/v3/files/$fileId?alt=media")
                val conn = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "GET"
                    connectTimeout = 15_000
                    readTimeout = 60_000
                    setRequestProperty("Authorization", "Bearer $token")
                }
                try {
                    val code = conn.responseCode
                    if (code == 401 || code == 403) {
                        throw AuthResolutionRequiredException(if (code == 401) "AUTH_EXPIRED" else "AUTH_DENIED")
                    }
                    if (code == 404) {
                        throw AuthResolutionRequiredException("NO_BACKUP_FOUND")
                    }
                    if (code !in 200..299) {
                        throw IOException("HTTP_$code")
                    }
                    val totalBytes = if (expectedSize > 0L) expectedSize else conn.contentLengthLong
                    var bytesRead = 0L
                    val md = MessageDigest.getInstance("MD5")
                    conn.inputStream.use { input ->
                        FileOutputStream(outFile).use { output ->
                            val buf = ByteArray(DOWNLOAD_CHUNK_BYTES)
                            while (true) {
                                if (cancelRequested.get()) {
                                    outFile.delete()
                                    mainHandler.post { result.success(mapOf("status" to "cancelled")) }
                                    return@execute
                                }
                                val r = input.read(buf)
                                if (r == -1) break
                                bytesRead += r
                                if (bytesRead > MAX_BACKUP_BYTES) {
                                    outFile.delete()
                                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_TOO_LARGE")) }
                                    return@execute
                                }
                                md.update(buf, 0, r)
                                output.write(buf, 0, r)
                                emitEvent(
                                    "downloadProgress",
                                    mapOf("bytesTransferred" to bytesRead, "totalBytes" to totalBytes)
                                )
                            }
                            output.flush()
                        }
                    }
                    if (bytesRead <= 0L || (expectedSize > 0L && bytesRead != expectedSize)) {
                        outFile.delete()
                        mainHandler.post { result.success(mapOf("status" to "error", "code" to "DOWNLOAD_INTERRUPTED")) }
                        return@execute
                    }
                    val actualMd5 = md.digest().joinToString("") { "%02x".format(it) }
                    if (!expectedMd5.isNullOrBlank() && !actualMd5.equals(expectedMd5, ignoreCase = true)) {
                        outFile.delete()
                        mainHandler.post { result.success(mapOf("status" to "error", "code" to "CORRUPTED_BACKUP")) }
                        return@execute
                    }
                    mainHandler.post {
                        result.success(
                            mapOf(
                                "status" to "downloaded",
                                "filePath" to outFile.absolutePath,
                                "sizeBytes" to bytesRead
                            )
                        )
                    }
                } finally {
                    conn.disconnect()
                }
            } catch (e: AuthResolutionRequiredException) {
                stagedFile?.delete()
                mainHandler.post { result.success(mapOf("status" to "error", "code" to e.code)) }
            } catch (e: Exception) {
                stagedFile?.delete()
                mainHandler.post {
                    result.success(mapOf("status" to "error", "code" to classifyHttpOrIoError(e)))
                }
            }
        }
    }

    private fun classifyHttpOrIoError(e: Exception): String {
        val msg = e.message ?: ""
        return when {
            msg.contains("enospc", ignoreCase = true) ||
                msg.contains("no space", ignoreCase = true) -> "INSUFFICIENT_DEVICE_STORAGE"
            msg.contains("UnknownHost", ignoreCase = true) ||
                msg.contains("SocketTimeout", ignoreCase = true) ||
                msg.contains("ConnectException", ignoreCase = true) ||
                !isNetworkConnected() -> "NETWORK_UNAVAILABLE"
            else -> "TRANSFER_INTERRUPTED"
        }
    }
}
