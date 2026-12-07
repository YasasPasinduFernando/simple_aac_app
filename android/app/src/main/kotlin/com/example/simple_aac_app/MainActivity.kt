package com.example.simple_aac_app

import android.app.Activity
import android.app.KeyguardManager
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Rect
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.MediaStore
import android.provider.OpenableColumns
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.label.ImageLabel
import com.google.mlkit.vision.label.ImageLabeler
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import com.google.mlkit.vision.objects.DetectedObject
import com.google.mlkit.vision.objects.ObjectDetection
import com.google.mlkit.vision.objects.ObjectDetector
import com.google.mlkit.vision.objects.defaults.ObjectDetectorOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.concurrent.CancellationException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private val channelName = "aac_backup"
    private val visionChannelName = "aac_vision"
    private val authChannelName = "aac_auth"
    private val orientationChannelName = "aac_orientation"
    private val lifecycleChannelName = "aac_lifecycle"
    private val nearbyChannelName = "aac_nearby"
    private val nearbyEventsChannelName = "aac_nearby_events"
    private val driveChannelName = "aac_drive"
    private val driveEventsChannelName = "aac_drive_events"
    private var nearbyManager: NearbySharingManager? = null
    private var googleDriveManager: GoogleDriveBackupManager? = null
    private var externalImportHandler: ExternalImportHandler? = null
    private var isSystemProcessRecreation = false
    private var currentFolderStack: ArrayList<String> = ArrayList()
    private var restoredFolderStack: ArrayList<String>? = null
    private var isLandscapeMode = false
    private var isKeepScreenOnEnabled = false
    private val REQUEST_CODE_CONFIRM_CREDENTIAL = 9482
    private val REQUEST_CODE_DRIVE_CREATE = 9485
    private val REQUEST_CODE_DRIVE_OPEN = 9486
    private var pendingAuthResult: MethodChannel.Result? = null
    private var pendingDriveCreateResult: MethodChannel.Result? = null
    private var pendingDriveCreateSourcePath: String? = null
    private var pendingDriveOpenResult: MethodChannel.Result? = null
    private val driveIoExecutor = Executors.newSingleThreadExecutor()
    private val visionExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun getOrCreateExternalImportHandler(): ExternalImportHandler {
        return externalImportHandler ?: ExternalImportHandler(applicationContext).also {
            externalImportHandler = it
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        androidx.core.view.WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
        if (savedInstanceState != null) {
            isSystemProcessRecreation = true
            restoredFolderStack = savedInstanceState.getStringArrayList("saved_parent_stack_ids")
            if (savedInstanceState.getBoolean("keep_screen_on", false)) {
                applyKeepScreenOn(true)
            }
        }
        getOrCreateExternalImportHandler().also { handler ->
            handler.attachActivity(this)
            handler.cleanupAllStagedFiles()
            if (savedInstanceState == null) {
                handler.handleIntent(intent, isWarmStart = false)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        externalImportHandler?.handleIntent(intent, isWarmStart = true)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean("is_process_recreation", true)
        outState.putBoolean("keep_screen_on", isKeepScreenOnEnabled)
        if (currentFolderStack.isNotEmpty()) {
            outState.putStringArrayList("saved_parent_stack_ids", currentFolderStack)
        }
    }

    private data class ActiveGifSession(
        val isCancelled: AtomicBoolean,
        val future: Future<*>
    )
    private val activeGifSessions = ConcurrentHashMap<String, ActiveGifSession>()

    override fun setRequestedOrientation(requestedOrientation: Int) {
        try {
            // When in landscape mode, upgrade USER_LANDSCAPE requests (typically issued by
            // Flutter's PlatformPlugin) to SENSOR_LANDSCAPE so 180° rotation works even
            // when Android system Auto-rotate is locked/OFF.
            val resolvedOrientation = if (isLandscapeMode && requestedOrientation == ActivityInfo.SCREEN_ORIENTATION_USER_LANDSCAPE) {
                ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
            } else {
                requestedOrientation
            }
            super.setRequestedOrientation(resolvedOrientation)
        } catch (_: Exception) {
            super.setRequestedOrientation(requestedOrientation)
        }
    }

    private fun applyOrientationMode(mode: String) {
        try {
            when (mode) {
                "landscape" -> {
                    isLandscapeMode = true
                    super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE)
                }
                "landscapeLeft" -> {
                    isLandscapeMode = true
                    super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE)
                }
                "landscapeRight" -> {
                    isLandscapeMode = true
                    super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE)
                }
                else -> {
                    isLandscapeMode = false
                    super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_PORTRAIT)
                }
            }
        } catch (_: Exception) {}
    }

    private var imageLabeler: ImageLabeler? = null
    private var objectDetector: ObjectDetector? = null

    private fun getLabeler(): ImageLabeler {
        return imageLabeler ?: ImageLabeling.getClient(
            ImageLabelerOptions.Builder()
                .setConfidenceThreshold(0.52f)
                .build()
        ).also { imageLabeler = it }
    }

    private fun getDetector(): ObjectDetector {
        return objectDetector ?: ObjectDetection.getClient(
            ObjectDetectorOptions.Builder()
                .setDetectorMode(ObjectDetectorOptions.SINGLE_IMAGE_MODE)
                .enableMultipleObjects()
                .enableClassification()
                .build()
        ).also { objectDetector = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val extChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ExternalImportHandler.CHANNEL_NAME
        )
        getOrCreateExternalImportHandler().attachChannel(extChannel)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "saveFileToDownloads") {
                    val filePath = call.argument<String>("filePath")
                    val rawName = call.argument<String>("fileName") ?: "aac_backup.zip"
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Missing source file path", null)
                        return@setMethodCallHandler
                    }
                    val srcFile = File(filePath)
                    if (!isPermittedAppOwnedFile(srcFile)) {
                        result.error("FORBIDDEN_PATH", "Source file must be app-owned", null)
                        return@setMethodCallHandler
                    }
                    if (!srcFile.exists() || !srcFile.isFile || srcFile.length() <= 0L) {
                        result.error("FILE_MISSING", "Source file is missing or empty", null)
                        return@setMethodCallHandler
                    }
                    val safeName = sanitizeDownloadFileName(rawName)
                    driveIoExecutor.execute {
                        try {
                            val savedPath = saveFileToDownloads(srcFile, safeName)
                            mainHandler.post { result.success(savedPath) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("SAVE_FAILED", e.message, null) }
                        }
                    }
                } else if (call.method == "saveToDownloads") {
                    val fileName = call.argument<String>("fileName") ?: "aac_backup.zip"
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes == null) {
                        result.error("NO_BYTES", "No bytes provided", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val savedPath = saveToDownloads(fileName, bytes)
                        result.success(savedPath)
                    } catch (e: Exception) {
                        result.error("SAVE_FAILED", e.message, null)
                    }
                } else if (call.method == "getSdkVersion") {
                    result.success(Build.VERSION.SDK_INT)
                } else if (call.method == "getDeviceMemoryClassMb") {
                    val am = getSystemService(Context.ACTIVITY_SERVICE) as? android.app.ActivityManager
                    result.success(am?.memoryClass ?: 128)
                } else if (call.method == "createDocumentFromFile") {
                    val filePath = call.argument<String>("filePath")
                    val suggestedName = call.argument<String>("suggestedName") ?: "SimpleAAC_Backup.zip"
                    val mimeType = call.argument<String>("mimeType") ?: "application/zip"
                    if (filePath.isNullOrBlank()) {
                        result.success(mapOf("status" to "error", "code" to "FILE_MISSING"))
                        return@setMethodCallHandler
                    }
                    val src = File(filePath)
                    if (!src.exists() || src.length() <= 0L) {
                        result.success(mapOf("status" to "error", "code" to "FILE_MISSING"))
                        return@setMethodCallHandler
                    }
                    if (pendingDriveCreateResult != null) {
                        result.success(mapOf("status" to "error", "code" to "BUSY"))
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = mimeType
                            putExtra(Intent.EXTRA_TITLE, suggestedName)
                        }
                        pendingDriveCreateResult = result
                        pendingDriveCreateSourcePath = filePath
                        startActivityForResult(intent, REQUEST_CODE_DRIVE_CREATE)
                    } catch (_: ActivityNotFoundException) {
                        pendingDriveCreateResult = null
                        pendingDriveCreateSourcePath = null
                        result.success(mapOf("status" to "no_provider"))
                    } catch (e: Exception) {
                        pendingDriveCreateResult = null
                        pendingDriveCreateSourcePath = null
                        result.success(mapOf("status" to "error", "code" to "LAUNCH_FAILED"))
                    }
                } else if (call.method == "openDocumentToTempFile") {
                    if (pendingDriveOpenResult != null) {
                        result.success(mapOf("status" to "error", "code" to "BUSY"))
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/zip"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf(
                                    "application/zip",
                                    "application/x-zip-compressed",
                                    "application/octet-stream"
                                )
                            )
                        }
                        pendingDriveOpenResult = result
                        startActivityForResult(intent, REQUEST_CODE_DRIVE_OPEN)
                    } catch (_: ActivityNotFoundException) {
                        pendingDriveOpenResult = null
                        result.success(mapOf("status" to "no_provider"))
                    } catch (e: Exception) {
                        pendingDriveOpenResult = null
                        result.success(mapOf("status" to "error", "code" to "LAUNCH_FAILED"))
                    }
                } else if (call.method == "shareFile") {
                    val filePath = call.argument<String>("filePath")
                    val mimeType = call.argument<String>("mimeType") ?: "application/zip"
                    val chooserTitle = call.argument<String>("title") ?: "Share"
                    if (filePath.isNullOrBlank()) {
                        result.error("NO_PATH", "No filePath provided", null)
                        return@setMethodCallHandler
                    }
                    try {
                        shareFileViaChooser(filePath, mimeType, chooserTitle)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE_FAILED", e.message, null)
                    }
                } else if (call.method == "openExternalUrl") {
                    val rawUrl = call.argument<String>("url")
                    if (rawUrl == null || (!rawUrl.startsWith("https://") && !rawUrl.startsWith("http://"))) {
                        result.error("INVALID_URL", "Invalid HTTP/HTTPS URL", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(rawUrl))
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("LAUNCH_FAILED", e.message, null)
                    }
                } else if (call.method == "openTtsInstaller") {
                    try {
                        val installIntent = Intent(android.speech.tts.TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            val settingsIntent = Intent("com.android.settings.TTS_SETTINGS").apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, authChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isDeviceSecure" -> {
                        val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                        val isSecure = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            keyguardManager?.isDeviceSecure == true
                        } else {
                            keyguardManager?.isKeyguardSecure == true
                        }
                        result.success(isSecure)
                    }
                    "authenticate" -> {
                        val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                        val isSecure = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            keyguardManager?.isDeviceSecure == true
                        } else {
                            keyguardManager?.isKeyguardSecure == true
                        }
                        if (!isSecure || keyguardManager == null) {
                            result.success(mapOf("success" to false, "reason" to "no_device_lock"))
                            return@setMethodCallHandler
                        }
                        val title = call.argument<String>("title") ?: "Caregiver Verification"
                        val description = call.argument<String>("description") ?: "Confirm phone lock to continue"
                        val intent = try {
                            keyguardManager.createConfirmDeviceCredentialIntent(title, description)
                        } catch (_: Exception) {
                            null
                        }
                        if (intent != null) {
                            try {
                                pendingAuthResult?.success(mapOf("success" to false, "reason" to "superseded"))
                                pendingAuthResult = result
                                startActivityForResult(intent, REQUEST_CODE_CONFIRM_CREDENTIAL)
                            } catch (_: Exception) {
                                pendingAuthResult = null
                                result.success(mapOf("success" to false, "reason" to "not_available"))
                            }
                        } else {
                            result.success(mapOf("success" to false, "reason" to "not_available"))
                        }
                    }
                    "openSecuritySettings" -> {
                        val candidates = listOf(
                            android.provider.Settings.ACTION_SECURITY_SETTINGS,
                            android.app.admin.DevicePolicyManager.ACTION_SET_NEW_PASSWORD,
                            android.provider.Settings.ACTION_SETTINGS
                        )
                        var opened = false
                        for (action in candidates) {
                            try {
                                val intent = Intent(action)
                                if (intent.resolveActivity(packageManager) != null) {
                                    startActivity(intent)
                                    opened = true
                                    break
                                }
                            } catch (_: Exception) {
                                // Try next OEM-compatible settings action
                            }
                        }
                        result.success(opened)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, visionChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "analyzeImage") {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("NO_PATH", "Image path is required", null)
                        return@setMethodCallHandler
                    }
                    visionExecutor.execute {
                        try {
                            val response = analyzeImageOffline(path)
                            mainHandler.post { result.success(response) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("ANALYSIS_FAILED", e.message ?: "Offline vision analysis failed", null)
                            }
                        }
                    }
                } else if (call.method == "probeVideoDuration") {
                    val inputPath = call.argument<String>("inputPath")
                    if (inputPath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "inputPath is required", null)
                        return@setMethodCallHandler
                    }
                    visionExecutor.execute {
                        try {
                            val durationMs = VideoGifEncoder.probeDurationMs(applicationContext, inputPath)
                            mainHandler.post { result.success(durationMs) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("PROBE_FAILED", e.message ?: "Could not inspect video", null)
                            }
                        }
                    }
                } else if (call.method == "convertVideoToGif") {
                    val inputPath = call.argument<String>("inputPath")
                    val outputPath = call.argument<String>("outputPath")
                    val trimToLimit = call.argument<Boolean>("trimToLimit") ?: false
                    val sessionId = call.argument<String>("sessionId") ?: System.currentTimeMillis().toString()
                    if (inputPath.isNullOrBlank() || outputPath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "inputPath and outputPath are required", null)
                        return@setMethodCallHandler
                    }
                    val isCancelled = AtomicBoolean(false)
                    lateinit var future: Future<*>
                    future = visionExecutor.submit {
                        try {
                            val res = VideoGifEncoder.convertVideoToGif(
                                applicationContext,
                                inputPath,
                                outputPath,
                                trimToLimit,
                                isCancelled = { isCancelled.get() }
                            )
                            mainHandler.post {
                                activeGifSessions.remove(sessionId)
                                result.success(
                                    mapOf(
                                        "outputPath" to res.outputPath,
                                        "durationMs" to res.durationMs,
                                        "encodedDurationMs" to res.encodedDurationMs,
                                        "trimmed" to res.trimmed,
                                        "frameCount" to res.frameCount,
                                        "width" to res.width,
                                        "height" to res.height,
                                        "sizeBytes" to res.sizeBytes
                                    )
                                )
                            }
                        } catch (e: VideoTooLongException) {
                            mainHandler.post {
                                activeGifSessions.remove(sessionId)
                                result.error("VIDEO_TOO_LONG", e.message, mapOf("durationMs" to e.durationMs))
                            }
                        } catch (e: CancellationException) {
                            mainHandler.post {
                                activeGifSessions.remove(sessionId)
                                result.error("CANCELLED", "GIF conversion was cancelled", null)
                            }
                        } catch (e: Exception) {
                            mainHandler.post {
                                activeGifSessions.remove(sessionId)
                                if (isCancelled.get() || Thread.currentThread().isInterrupted) {
                                    result.error("CANCELLED", "GIF conversion was cancelled", null)
                                } else {
                                    result.error("GIF_ENCODE_FAILED", e.message ?: "Failed to convert video to GIF", null)
                                }
                            }
                        }
                    }
                    activeGifSessions[sessionId] = ActiveGifSession(isCancelled, future)
                } else if (call.method == "cancelVideoToGif") {
                    val sessionId = call.argument<String>("sessionId")
                    if (!sessionId.isNullOrBlank()) {
                        val session = activeGifSessions[sessionId]
                        if (session != null) {
                            session.isCancelled.set(true)
                            session.future.cancel(true)
                        }
                    }
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, orientationChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setOrientation" -> {
                        val mode = call.argument<String>("mode") ?: "portrait"
                        applyOrientationMode(mode)
                        result.success(true)
                    }
                    "getOrientation" -> {
                        val currentMode = if (isLandscapeMode) "landscape" else "portrait"
                        result.success(currentMode)
                    }
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        applyKeepScreenOn(enabled)
                        result.success(true)
                    }
                    "getAppInfo" -> {
                        try {
                            val pInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, 0)
                            }
                            val vName = pInfo.versionName ?: "2.0.1"
                            val vCode = androidx.core.content.pm.PackageInfoCompat
                                .getLongVersionCode(pInfo).toInt()
                            result.success(
                                mapOf(
                                    "versionName" to vName,
                                    "versionCode" to vCode,
                                    "sdkInt" to Build.VERSION.SDK_INT
                                )
                            )
                        } catch (_: Exception) {
                            result.success(
                                mapOf(
                                    "versionName" to "2.0.1",
                                    "versionCode" to 20,
                                    "sdkInt" to Build.VERSION.SDK_INT
                                )
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, lifecycleChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getNavigationRestoreInfo" -> {
                        val response = mapOf(
                            "isSystemProcessRecreation" to isSystemProcessRecreation,
                            "folderStackIds" to (restoredFolderStack ?: currentFolderStack)
                        )
                        isSystemProcessRecreation = false
                        restoredFolderStack = null
                        result.success(response)
                    }
                    "syncFolderStack" -> {
                        val stack = call.argument<List<String>>("folderStackIds") ?: emptyList()
                        currentFolderStack = ArrayList(stack)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        val manager = nearbyManager ?: NearbySharingManager(this).also { nearbyManager = it }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nearbyChannelName)
            .setMethodCallHandler { call, result ->
                manager.handleMethodCall(call, result)
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, nearbyEventsChannelName)
            .setStreamHandler(manager)

        val driveMgr = googleDriveManager ?: GoogleDriveBackupManager(this).also { googleDriveManager = it }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, driveChannelName)
            .setMethodCallHandler { call, result ->
                driveMgr.handleMethodCall(call, result)
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, driveEventsChannelName)
            .setStreamHandler(driveMgr)
    }

    private fun analyzeImageOffline(path: String): Map<String, Any> {
        val file = File(path)
        if (!file.exists()) {
            throw IllegalArgumentException("Image file does not exist")
        }

        val (imgWidth, imgHeight, lumaMean, lumaStdDev) = measureLumaStats(path)
        val tooDark = lumaMean < 10.0 && lumaStdDev < 8.0
        val tooFlat = lumaStdDev < 6.0
        val isTooDarkOrBlank = tooDark || tooFlat

        val inputImage = InputImage.fromFilePath(applicationContext, Uri.fromFile(file))
        val effectiveW = max(1, if (imgWidth > 0) imgWidth else inputImage.width)
        val effectiveH = max(1, if (imgHeight > 0) imgHeight else inputImage.height)

        val labelTask = getLabeler().process(inputImage)
        val objectTask = getDetector().process(inputImage)
        Tasks.await(Tasks.whenAllComplete(labelTask, objectTask))

        val labels = if (labelTask.isSuccessful) labelTask.result else emptyList<ImageLabel>()
        val objects = if (objectTask.isSuccessful) objectTask.result else emptyList<DetectedObject>()

        val concreteLabels = mutableListOf<String>()
        var topConfidence = 0.0
        for (item in labels) {
            val text = item.text.trim()
            if (text.isEmpty()) continue
            val lower = text.lowercase()
            if (GENERIC_SURFACE_TAGS.contains(lower)) continue
            if (item.confidence > topConfidence) {
                topConfidence = item.confidence.toDouble()
            }
            if (!concreteLabels.any { it.equals(text, ignoreCase = true) }) {
                concreteLabels.add(text)
            }
        }

        var salientObjectCount = 0
        val objectCategoryLabels = mutableListOf<String>()
        val frameArea = effectiveW.toDouble() * effectiveH.toDouble()
        for (obj in objects) {
            if (!isReasonableForegroundBox(obj.boundingBox, frameArea)) continue
            salientObjectCount++
            for (cat in obj.labels) {
                val catText = cat.text.trim()
                if (catText.isEmpty() || GENERIC_SURFACE_TAGS.contains(catText.lowercase())) continue
                if (cat.confidence > topConfidence) {
                    topConfidence = cat.confidence.toDouble()
                }
                if (!objectCategoryLabels.any { it.equals(catText, ignoreCase = true) }) {
                    objectCategoryLabels.add(catText)
                }
            }
        }

        // Prefer specific 400-class ImageLabeler words; fall back to coarse ObjectDetector category if needed.
        val mergedSuggestions = mutableListOf<String>()
        for (label in concreteLabels) {
            if (mergedSuggestions.size >= 3) break
            mergedSuggestions.add(label)
        }
        if (mergedSuggestions.isEmpty()) {
            for (cat in objectCategoryLabels) {
                if (mergedSuggestions.size >= 2) break
                mergedSuggestions.add(cat)
            }
        }

        val hasObject = !isTooDarkOrBlank &&
            (concreteLabels.isNotEmpty() || (salientObjectCount > 0 && lumaStdDev >= 9.0))

        return mapOf(
            "hasObject" to hasObject,
            "isTooDarkOrBlank" to isTooDarkOrBlank,
            "labels" to if (hasObject) mergedSuggestions else emptyList<String>(),
            "topConfidence" to topConfidence,
            "objectCount" to salientObjectCount
        )
    }

    private fun isReasonableForegroundBox(box: Rect, frameArea: Double): Boolean {
        val boxArea = box.width().toDouble() * box.height().toDouble()
        if (boxArea <= 0.0 || frameArea <= 0.0) return false
        val ratio = boxArea / frameArea
        return ratio in 0.015..0.96
    }

    private data class LumaStats(
        val width: Int,
        val height: Int,
        val mean: Double,
        val stdDev: Double
    )

    private fun measureLumaStats(path: String): LumaStats {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val rawW = bounds.outWidth
        val rawH = bounds.outHeight
        if (rawW <= 0 || rawH <= 0) {
            return LumaStats(0, 0, 0.0, 0.0)
        }

        var sample = 1
        while ((rawW / sample) > 96 || (rawH / sample) > 96) {
            sample *= 2
        }
        val opts = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.RGB_565
        }
        val bmp = BitmapFactory.decodeFile(path, opts) ?: return LumaStats(rawW, rawH, 0.0, 0.0)
        return try {
            val w = bmp.width
            val h = bmp.height
            val pixels = IntArray(w * h)
            bmp.getPixels(pixels, 0, w, 0, 0, w, h)
            var sum = 0.0
            var sumSq = 0.0
            for (px in pixels) {
                val r = (px shr 16) and 0xFF
                val g = (px shr 8) and 0xFF
                val b = px and 0xFF
                val luma = 0.299 * r + 0.587 * g + 0.114 * b
                sum += luma
                sumSq += luma * luma
            }
            val n = pixels.size.coerceAtLeast(1)
            val mean = sum / n
            val variance = max(0.0, (sumSq / n) - (mean * mean))
            LumaStats(rawW, rawH, mean, sqrt(variance))
        } finally {
            bmp.recycle()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (nearbyManager?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        nearbyManager?.stopAll()
        nearbyManager = null
        imageLabeler?.close()
        objectDetector?.close()
        imageLabeler = null
        objectDetector = null
        for (session in activeGifSessions.values) {
            session.isCancelled.set(true)
            session.future.cancel(true)
        }
        activeGifSessions.clear()
        visionExecutor.shutdown()
        super.onDestroy()
    }

    companion object {
        private val GENERIC_SURFACE_TAGS = setOf(
            "wall",
            "floor",
            "flooring",
            "ceiling",
            "plaster",
            "concrete",
            "asphalt",
            "wood",
            "hardwood",
            "laminate flooring",
            "tile",
            "pattern",
            "texture",
            "rectangle",
            "square",
            "circle",
            "triangle",
            "line",
            "white",
            "black",
            "gray",
            "grey",
            "beige",
            "brown",
            "darkness",
            "light",
            "shadow",
            "blur",
            "monochrome",
            "colorfulness",
            "material property",
            "surface",
            "space",
            "emptiness",
            "room",
            "interior design",
            "font"
        )
    }

    private fun shareFileViaChooser(filePath: String, mimeType: String, chooserTitle: String) {
        val source = File(filePath)
        if (!source.exists() || source.length() <= 0L) {
            throw Exception("File does not exist: $filePath")
        }
        val shareCacheDir = File(cacheDir, "share_plus")
        if (!shareCacheDir.exists()) {
            shareCacheDir.mkdirs()
        }
        val targetFile = File(shareCacheDir, source.name)
        source.copyTo(targetFile, overwrite = true)

        val uri = FileProvider.getUriForFile(
            this,
            "${packageName}.flutter.share_provider",
            targetFile
        )
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newUri(contentResolver, targetFile.name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val targets = packageManager.queryIntentActivities(
            shareIntent,
            PackageManager.MATCH_DEFAULT_ONLY
        )
        for (resolveInfo in targets) {
            grantUriPermission(
                resolveInfo.activityInfo.packageName,
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
        }
        val chooser = Intent.createChooser(shareIntent, chooserTitle).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(chooser)
    }

    private fun isPermittedAppOwnedFile(file: File): Boolean {
        return try {
            val target = file.canonicalPath
            val allowedRoots = listOfNotNull(
                applicationContext.filesDir?.canonicalPath,
                applicationContext.cacheDir?.canonicalPath,
                applicationContext.applicationInfo?.dataDir?.let { File(it).canonicalPath }
            )
            allowedRoots.any { root ->
                target == root || target.startsWith("$root${File.separator}")
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun sanitizeDownloadFileName(raw: String): String {
        val base = raw.replace('\\', '/').substringAfterLast('/').trim()
        val cleaned = base.replace(Regex("[\\x00-\\x1F:*?\"<>|]"), "_")
            .replace("..", "_")
            .trim()
        return if (cleaned.isEmpty()) "aac_backup.zip" else cleaned
    }

    private fun saveFileToDownloads(srcFile: File, fileName: String): String {
        val buffer = ByteArray(64 * 1024)
        val downloadMimeType = if (fileName.endsWith(".sacc", ignoreCase = true)) {
            "application/vnd.lk.yasas.simpleaac.package"
        } else {
            "application/zip"
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, downloadMimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw Exception("Failed to create MediaStore entry")
            try {
                resolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(srcFile).use { input ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            out.write(buffer, 0, read)
                        }
                        out.flush()
                    }
                } ?: throw Exception("Failed to open output stream")
                val publishValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, publishValues, null, null)
                uri.toString()
            } catch (e: Exception) {
                try {
                    resolver.delete(uri, null, null)
                } catch (_: Exception) {}
                throw e
            }
        } else {
            val downloadsDir =
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            if (!downloadsDir.exists()) {
                downloadsDir.mkdirs()
            }
            val destFile = File(downloadsDir, fileName)
            val tmpFile = File(downloadsDir, "$fileName.tmp.${System.currentTimeMillis()}")
            try {
                FileOutputStream(tmpFile).use { out ->
                    FileInputStream(srcFile).use { input ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            out.write(buffer, 0, read)
                        }
                        out.flush()
                    }
                }
                if (destFile.exists()) {
                    destFile.delete()
                }
                if (!tmpFile.renameTo(destFile)) {
                    throw Exception("Failed to finalize Downloads file")
                }
                destFile.absolutePath
            } catch (e: Exception) {
                try {
                    if (tmpFile.exists()) tmpFile.delete()
                } catch (_: Exception) {}
                throw e
            }
        }
    }

    private fun saveToDownloads(fileName: String, bytes: ByteArray): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, "application/zip")
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw Exception("Failed to create MediaStore entry")
            resolver.openOutputStream(uri)?.use { stream ->
                stream.write(bytes)
            } ?: throw Exception("Failed to open output stream")
            uri.toString()
        } else {
            val downloadsDir =
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            if (!downloadsDir.exists()) {
                downloadsDir.mkdirs()
            }
            val file = File(downloadsDir, fileName)
            FileOutputStream(file).use { stream ->
                stream.write(bytes)
            }
            file.absolutePath
        }
    }

    private fun applyKeepScreenOn(enabled: Boolean) {
        isKeepScreenOnEnabled = enabled
        runOnUiThread {
            if (enabled) {
                window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (nearbyManager?.onActivityResult(requestCode, resultCode) == true) {
            return
        }
        if (googleDriveManager?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        if (externalImportHandler?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        if (requestCode == REQUEST_CODE_DRIVE_CREATE) {
            val pending = pendingDriveCreateResult
            val srcPath = pendingDriveCreateSourcePath
            pendingDriveCreateResult = null
            pendingDriveCreateSourcePath = null
            if (pending == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null || srcPath.isNullOrBlank()) {
                pending.success(mapOf("status" to "cancelled"))
                return
            }
            streamFileToDocumentUri(srcPath, uri, pending)
            return
        }
        if (requestCode == REQUEST_CODE_DRIVE_OPEN) {
            val pending = pendingDriveOpenResult
            pendingDriveOpenResult = null
            if (pending == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                pending.success(mapOf("status" to "cancelled"))
                return
            }
            streamDocumentUriToTempFile(uri, pending)
            return
        }
        if (requestCode == REQUEST_CODE_CONFIRM_CREDENTIAL) {
            val pending = pendingAuthResult
            pendingAuthResult = null
            if (resultCode == Activity.RESULT_OK) {
                pending?.success(mapOf("success" to true))
            } else {
                pending?.success(mapOf("success" to false, "reason" to "canceled"))
            }
        }
    }

    private fun queryDocumentMeta(uri: Uri): Pair<String?, Long> {
        var displayName: String? = null
        var sizeBytes = -1L
        try {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0 && !cursor.isNull(nameIdx)) {
                        displayName = cursor.getString(nameIdx)
                    }
                    val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) {
                        sizeBytes = cursor.getLong(sizeIdx)
                    }
                }
            }
        } catch (_: Exception) {
            // Provider may not support metadata projection; treat size as unknown (-1)
        }
        return Pair(displayName, sizeBytes)
    }

    private fun classifyDriveIoError(e: Exception, defaultCode: String): String {
        val msg = e.message?.lowercase() ?: ""
        return when {
            e is SecurityException -> "PERMISSION_DENIED"
            msg.contains("enospc") || msg.contains("no space") -> "INSUFFICIENT_STORAGE"
            msg.contains("quota") -> "QUOTA_EXCEEDED"
            msg.contains("network") || msg.contains("offline") || msg.contains("unknownhost") ||
                msg.contains("timed out") -> "NETWORK_UNAVAILABLE"
            else -> defaultCode
        }
    }

    private fun streamFileToDocumentUri(srcPath: String, uri: Uri, result: MethodChannel.Result) {
        driveIoExecutor.execute {
            val mainHandler = Handler(Looper.getMainLooper())
            try {
                val srcFile = File(srcPath)
                if (!srcFile.exists() || srcFile.length() <= 0L) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_MISSING")) }
                    return@execute
                }
                val expectedBytes = srcFile.length()
                var bytesWritten = 0L
                val outStream = contentResolver.openOutputStream(uri)
                if (outStream == null) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "WRITE_FAILED")) }
                    return@execute
                }
                outStream.use { output ->
                    FileInputStream(srcFile).use { input ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            output.write(buffer, 0, read)
                            bytesWritten += read
                        }
                    }
                    output.flush()
                }
                if (bytesWritten != expectedBytes) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "INCOMPLETE_WRITE")) }
                    return@execute
                }
                val (displayName, _) = queryDocumentMeta(uri)
                val authority = uri.authority ?: ""
                mainHandler.post {
                    result.success(
                        mapOf(
                            "status" to "exported",
                            "bytesWritten" to bytesWritten,
                            "displayName" to displayName,
                            "providerAuthority" to authority
                        )
                    )
                }
            } catch (e: Exception) {
                val code = classifyDriveIoError(e, "WRITE_FAILED")
                mainHandler.post { result.success(mapOf("status" to "error", "code" to code)) }
            }
        }
    }

    private fun streamDocumentUriToTempFile(uri: Uri, result: MethodChannel.Result) {
        driveIoExecutor.execute {
            val mainHandler = Handler(Looper.getMainLooper())
            val maxBytes = 250L * 1024L * 1024L
            var stagedFile: File? = null
            try {
                val (displayName, expectedSize) = queryDocumentMeta(uri)
                if (expectedSize > maxBytes) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_TOO_LARGE")) }
                    return@execute
                }
                val stagingDir = File(cacheDir, "drive_restore_staging")
                if (!stagingDir.exists()) {
                    stagingDir.mkdirs()
                }
                val availableBytes = try {
                    StatFs(stagingDir.absolutePath).availableBytes
                } catch (_: Exception) {
                    -1L
                }
                if (availableBytes > 0L && expectedSize > 0L && availableBytes < expectedSize + (4L * 1024L * 1024L)) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "INSUFFICIENT_STORAGE")) }
                    return@execute
                }
                val outFile = File(stagingDir, "drive_backup_${System.currentTimeMillis()}.zip")
                stagedFile = outFile
                val inStream = contentResolver.openInputStream(uri)
                if (inStream == null) {
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "DOWNLOAD_FAILED")) }
                    return@execute
                }
                var bytesRead = 0L
                inStream.use { input ->
                    FileOutputStream(outFile).use { output ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            bytesRead += read
                            if (bytesRead > maxBytes) {
                                outFile.delete()
                                mainHandler.post { result.success(mapOf("status" to "error", "code" to "FILE_TOO_LARGE")) }
                                return@execute
                            }
                            output.write(buffer, 0, read)
                        }
                    }
                }
                if (bytesRead <= 0L || (expectedSize > 0L && bytesRead != expectedSize)) {
                    outFile.delete()
                    mainHandler.post { result.success(mapOf("status" to "error", "code" to "PARTIAL_DOWNLOAD")) }
                    return@execute
                }
                val authority = uri.authority ?: ""
                mainHandler.post {
                    result.success(
                        mapOf(
                            "status" to "staged",
                            "filePath" to outFile.absolutePath,
                            "displayName" to displayName,
                            "sizeBytes" to bytesRead,
                            "expectedSizeBytes" to expectedSize,
                            "providerAuthority" to authority
                        )
                    )
                }
            } catch (e: Exception) {
                stagedFile?.delete()
                val code = classifyDriveIoError(e, "DOWNLOAD_FAILED")
                mainHandler.post { result.success(mapOf("status" to "error", "code" to code)) }
            }
        }
    }
}
