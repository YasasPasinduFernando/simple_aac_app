package com.example.simple_aac_app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.lang.ref.WeakReference
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Handles external Android ACTION_VIEW and ACTION_SEND intents, safely staging
 * untrusted content URIs into app-private cache using bounded 64 KB streaming.
 */
class ExternalImportHandler(private val context: Context) {

    companion object {
        const val CHANNEL_NAME = "aac_external_import"
        private const val STAGING_DIR_NAME = "external_import_staging"
        private const val EXTRA_HANDLED = "aac_external_import_handled"
        private const val STREAM_BUFFER_BYTES = 64 * 1024
        private const val MAX_STAGED_BYTES = 150L * 1024L * 1024L // 150 MB
        private const val MIN_FREE_BUFFER_BYTES = 32L * 1024L * 1024L // 32 MB
        const val REQUEST_CODE_PICK_ARCHIVE = 9489
    }

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var activityRef: WeakReference<Activity>? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingPickMaxBytes: Long = MAX_STAGED_BYTES

    @Volatile
    private var pendingPayload: Map<String, Any?>? = null

    fun attachActivity(activity: Activity?) {
        activityRef = if (activity != null) WeakReference(activity) else null
    }

    fun attachChannel(methodChannel: MethodChannel) {
        channel = methodChannel
        pendingPickResult = null
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPendingImport" -> {
                    result.success(pendingPayload)
                }
                "acknowledgeImport" -> {
                    val opId = call.argument<String>("operationId")
                    if (opId != null && pendingPayload?.get("operationId") == opId) {
                        pendingPayload = null
                    }
                    result.success(true)
                }
                "cleanupStagedFile" -> {
                    val path = call.argument<String>("stagedPath")
                    val deleted = deleteStagedFileSafely(path)
                    result.success(deleted)
                }
                "pickAndStageArchiveFile" -> {
                    val activity = activityRef?.get()
                    if (activity == null || activity.isFinishing) {
                        result.error("NO_ACTIVITY", "Activity unavailable", null)
                        return@setMethodCallHandler
                    }
                    if (pendingPickResult != null) {
                        result.error("PICKER_BUSY", "File picker is already open", null)
                        return@setMethodCallHandler
                    }
                    val maxBytesArg = call.argument<Number>("maxBytes")?.toLong()
                    pendingPickMaxBytes = (maxBytesArg ?: MAX_STAGED_BYTES)
                        .coerceIn(1024L, MAX_STAGED_BYTES)
                    pendingPickResult = result
                    try {
                        val pickerIntent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        activity.startActivityForResult(pickerIntent, REQUEST_CODE_PICK_ARCHIVE)
                    } catch (e: Exception) {
                        pendingPickResult = null
                        result.error("PICKER_FAILED", e.message ?: "Unable to open file picker", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE_PICK_ARCHIVE) return false
        val pending = pendingPickResult
        pendingPickResult = null
        if (pending == null) return true
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(mapOf("cancelled" to true))
            return true
        }
        val maxBytes = pendingPickMaxBytes
        val mimeType = try {
            context.contentResolver.getType(uri)
        } catch (_: Exception) {
            null
        }
        val opId = UUID.randomUUID().toString()
        ioExecutor.execute {
            val payload = try {
                stageUriToPrivateFile(
                    operationId = opId,
                    uri = uri,
                    mimeType = mimeType,
                    action = "ACTION_OPEN_DOCUMENT",
                    maxBytes = maxBytes,
                )
            } catch (_: Throwable) {
                errorPayload(
                    operationId = opId,
                    errorCode = "FILE_UNAVAILABLE",
                    displayName = null,
                )
            }
            mainHandler.post {
                pending.success(payload)
            }
        }
        return true
    }

    fun cleanupAllStagedFiles() {
        ioExecutor.execute {
            try {
                val activePath = (pendingPayload?.get("stagedPath") as? String)?.let {
                    File(it).canonicalPath
                }
                val dir = File(context.cacheDir, STAGING_DIR_NAME)
                if (dir.exists()) {
                    dir.listFiles()?.forEach { file ->
                        if (activePath == null || file.canonicalPath != activePath) {
                            file.deleteRecursively()
                        }
                    }
                }
            } catch (_: Exception) {}
        }
    }

    fun deleteStagedFileSafely(path: String?): Boolean {
        if (path.isNullOrBlank()) return false
        return try {
            val stagingRoot = File(context.cacheDir, STAGING_DIR_NAME).canonicalFile
            val target = File(path).canonicalFile
            if (target.path.startsWith(stagingRoot.path + File.separator) && target.exists()) {
                target.delete()
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    fun handleIntent(intent: Intent?, isWarmStart: Boolean) {
        if (intent == null) return
        val action = intent.action ?: return
        if (action != Intent.ACTION_VIEW &&
            action != Intent.ACTION_SEND &&
            action != Intent.ACTION_SEND_MULTIPLE
        ) {
            return
        }
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            return
        }
        if (intent.getBooleanExtra(EXTRA_HANDLED, false)) {
            return
        }
        intent.putExtra(EXTRA_HANDLED, true)

        val operationId = UUID.randomUUID().toString()

        if (action == Intent.ACTION_SEND_MULTIPLE) {
            val multiCount = intent.clipData?.itemCount ?: 2
            if (multiCount > 1) {
                deliverPayload(
                    errorPayload(
                        operationId = operationId,
                        errorCode = "MULTIPLE_FILES_NOT_SUPPORTED",
                        displayName = null,
                    ),
                    isWarmStart = isWarmStart,
                )
                return
            }
        }

        if (action == Intent.ACTION_SEND && (intent.clipData?.itemCount ?: 0) > 1) {
            deliverPayload(
                errorPayload(
                    operationId = operationId,
                    errorCode = "MULTIPLE_FILES_NOT_SUPPORTED",
                    displayName = null,
                ),
                isWarmStart = isWarmStart,
            )
            return
        }

        val uri = extractUri(intent)
        if (uri == null) {
            deliverPayload(
                errorPayload(
                    operationId = operationId,
                    errorCode = "FILE_UNAVAILABLE",
                    displayName = null,
                ),
                isWarmStart = isWarmStart,
            )
            return
        }

        val scheme = uri.scheme?.lowercase() ?: ""
        if (scheme != "content" && scheme != "file") {
            deliverPayload(
                errorPayload(
                    operationId = operationId,
                    errorCode = "UNSUPPORTED_URI_SCHEME",
                    displayName = null,
                ),
                isWarmStart = isWarmStart,
            )
            return
        }

        if (scheme == "file" && isInsideAppPrivateDir(uri)) {
            deliverPayload(
                errorPayload(
                    operationId = operationId,
                    errorCode = "PERMISSION_DENIED",
                    displayName = null,
                ),
                isWarmStart = isWarmStart,
            )
            return
        }

        val mimeType = intent.type ?: context.contentResolver.getType(uri)
        ioExecutor.execute {
            val payload = stageUriToPrivateFile(
                operationId = operationId,
                uri = uri,
                mimeType = mimeType,
                action = action,
            )
            deliverPayload(payload, isWarmStart = isWarmStart)
        }
    }

    @Suppress("DEPRECATION")
    private fun extractUri(intent: Intent): Uri? {
        if (intent.action == Intent.ACTION_VIEW) {
            intent.data?.let { return it }
            return intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
        }
        val streamUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (streamUri != null) return streamUri
        intent.data?.let { return it }
        return intent.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
    }

    private fun isInsideAppPrivateDir(uri: Uri): Boolean {
        val rawPath = uri.path ?: return false
        return try {
            val targetCanonical = File(rawPath).canonicalPath
            val dataCanonical = File(context.applicationInfo.dataDir).canonicalPath
            targetCanonical == dataCanonical || targetCanonical.startsWith("$dataCanonical${File.separator}")
        } catch (_: Exception) {
            true
        }
    }

    private fun stageUriToPrivateFile(
        operationId: String,
        uri: Uri,
        mimeType: String?,
        action: String,
        maxBytes: Long = MAX_STAGED_BYTES,
    ): Map<String, Any?> {
        var displayName = "shared_package.zip"
        var declaredSize = -1L

        try {
            context.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0) {
                        val rawName = cursor.getString(nameIdx)
                        if (!rawName.isNullOrBlank()) {
                            displayName = sanitizeDisplayName(rawName)
                        }
                    }
                    val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) {
                        declaredSize = cursor.getLong(sizeIdx)
                    }
                }
            }
        } catch (_: SecurityException) {
            return errorPayload(operationId, "PERMISSION_DENIED", displayName)
        } catch (_: Exception) {
            // Continue with fallback filename if provider omits query metadata.
        }

        if (declaredSize == 0L) {
            return errorPayload(operationId, "EMPTY_FILE", displayName)
        }
        if (declaredSize > maxBytes) {
            return errorPayload(operationId, "FILE_TOO_LARGE", displayName)
        }

        val availableBytes = try {
            StatFs(context.cacheDir.absolutePath).availableBytes
        } catch (_: Exception) {
            Long.MAX_VALUE
        }
        val requiredBytes = if (declaredSize > 0) declaredSize + MIN_FREE_BUFFER_BYTES else MIN_FREE_BUFFER_BYTES
        if (availableBytes < requiredBytes) {
            return errorPayload(operationId, "INSUFFICIENT_STORAGE", displayName)
        }

        val stagingDir = File(context.cacheDir, STAGING_DIR_NAME)
        if (!stagingDir.exists()) {
            stagingDir.mkdirs()
        }
        val stagedFile = File(stagingDir, "import_${UUID.randomUUID()}.zip")

        var totalRead = 0L
        try {
            val inputStream = context.contentResolver.openInputStream(uri)
                ?: return errorPayload(
                    operationId,
                    if (!isNetworkAvailable()) "OFFLINE_REMOTE_FILE" else "FILE_UNAVAILABLE",
                    displayName,
                )

            inputStream.use { input ->
                val buffer = ByteArray(STREAM_BUFFER_BYTES)
                val firstRead = input.read(buffer)
                if (firstRead <= 0) {
                    return errorPayload(operationId, "EMPTY_FILE", displayName)
                }
                if (!hasZipMagicBytes(buffer, firstRead)) {
                    return errorPayload(operationId, "UNSUPPORTED_FORMAT", displayName)
                }
                FileOutputStream(stagedFile).use { output ->
                    totalRead = firstRead.toLong()
                    if (totalRead > maxBytes) {
                        stagedFile.delete()
                        return errorPayload(operationId, "FILE_TOO_LARGE", displayName)
                    }
                    output.write(buffer, 0, firstRead)
                    while (true) {
                        val read = input.read(buffer)
                        if (read == -1) break
                        totalRead += read
                        if (totalRead > maxBytes) {
                            stagedFile.delete()
                            return errorPayload(operationId, "FILE_TOO_LARGE", displayName)
                        }
                        output.write(buffer, 0, read)
                    }
                    output.flush()
                }
            }
        } catch (_: SecurityException) {
            stagedFile.delete()
            return errorPayload(operationId, "PERMISSION_DENIED", displayName)
        } catch (_: FileNotFoundException) {
            stagedFile.delete()
            return errorPayload(
                operationId,
                if (!isNetworkAvailable()) "OFFLINE_REMOTE_FILE" else "FILE_UNAVAILABLE",
                displayName,
            )
        } catch (_: IOException) {
            stagedFile.delete()
            return errorPayload(
                operationId,
                if (!isNetworkAvailable()) "OFFLINE_REMOTE_FILE" else "INCOMPLETE_OR_READ_FAILED",
                displayName,
            )
        } catch (_: Exception) {
            stagedFile.delete()
            return errorPayload(operationId, "READ_FAILED", displayName)
        }

        if (totalRead <= 0L) {
            stagedFile.delete()
            return errorPayload(operationId, "INCOMPLETE_OR_READ_FAILED", displayName)
        }

        return mapOf(
            "operationId" to operationId,
            "stagedPath" to stagedFile.absolutePath,
            "displayName" to displayName,
            "mimeType" to mimeType,
            "sizeBytes" to totalRead,
            "action" to action,
            "errorCode" to null,
        )
    }

    private fun hasZipMagicBytes(header: ByteArray, length: Int): Boolean {
        if (length < 4) return false
        val b0 = header[0].toInt() and 0xFF
        val b1 = header[1].toInt() and 0xFF
        val b2 = header[2].toInt() and 0xFF
        val b3 = header[3].toInt() and 0xFF
        return b0 == 0x50 &&
            b1 == 0x4B &&
            ((b2 == 0x03 && b3 == 0x04) ||
                (b2 == 0x05 && b3 == 0x06) ||
                (b2 == 0x07 && b3 == 0x08))
    }

    private fun sanitizeDisplayName(raw: String): String {
        val base = raw.replace('\\', '/').substringAfterLast('/').trim()
        val cleaned = base.replace(Regex("[\\x00-\\x1F:*?\"<>|]"), "_")
            .replace("..", "_")
            .trim()
        if (cleaned.isEmpty()) return "shared_package.zip"
        return if (cleaned.length > 96) cleaned.substring(0, 96) else cleaned
    }

    private fun isNetworkAvailable(): Boolean {
        return try {
            val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return true
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val network = cm.activeNetwork ?: return false
                val caps = cm.getNetworkCapabilities(network) ?: return false
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            } else {
                @Suppress("DEPRECATION")
                cm.activeNetworkInfo?.isConnected == true
            }
        } catch (_: Exception) {
            true
        }
    }

    private fun errorPayload(
        operationId: String,
        errorCode: String,
        displayName: String?,
    ): Map<String, Any?> {
        return mapOf(
            "operationId" to operationId,
            "stagedPath" to null,
            "displayName" to (displayName ?: "shared_package.zip"),
            "mimeType" to null,
            "sizeBytes" to 0L,
            "action" to null,
            "errorCode" to errorCode,
        )
    }

    private fun deliverPayload(payload: Map<String, Any?>, isWarmStart: Boolean) {
        pendingPayload = payload
        if (isWarmStart || channel != null) {
            mainHandler.post {
                try {
                    channel?.invokeMethod("onExternalImport", payload)
                } catch (_: Exception) {
                    // Pending payload remains stored for getPendingImport() on resume.
                }
            }
        }
    }
}
