package com.example.simple_aac_app

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.ConnectionsClient
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Payload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import com.google.android.gms.nearby.connection.Strategy
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import kotlin.random.Random

/**
 * Lightweight native Google Nearby Connections manager using Strategy.P2P_POINT_TO_POINT.
 * Handles readiness checks, guided settings navigation, discovery, advertising,
 * auth-code confirmation, bounded transfer offer consent, and file-backed payload transfer.
 */
class NearbySharingManager(
    private val activity: Activity
) : EventChannel.StreamHandler {

    companion object {
        const val SERVICE_ID = "lk.yasas.simpleaac.nearby"
        const val REQUEST_CODE_NEARBY_PERMS = 9483
        const val REQUEST_CODE_ENABLE_BT = 9484
        const val MAX_TRANSFER_BYTES = 250L * 1024L * 1024L
        const val CONNECT_TIMEOUT_MS = 30_000L
        const val OFFER_TIMEOUT_MS = 60_000L
        private const val PREFS_NAME = "aac_nearby_prefs"
        private const val KEY_PERMS_REQUESTED_ONCE = "perms_requested_once"
    }

    private val connectionsClient: ConnectionsClient by lazy {
        Nearby.getConnectionsClient(activity)
    }
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingEnableBtResult: MethodChannel.Result? = null

    private var sessionGeneration: Long = 0L
    private var activeEndpointId: String? = null
    private var activePayloadId: Long? = null
    private var pendingSendFile: File? = null
    private var pendingSendOfferJson: String? = null
    private var awaitingOfferConsent: Boolean = false
    private val incomingFilePayloads = HashMap<Long, Payload>()
    private var timeoutRunnable: Runnable? = null

    private val sessionDeviceName: String by lazy { buildSessionDeviceName() }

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
            "requestPermissions" -> requestPermissions(result)
            "requestEnableBluetooth" -> requestEnableBluetooth(result)
            "openWifiSettings" -> {
                openWifiSettings()
                result.success(true)
            }
            "openLocationSettings" -> {
                openLocationSettings()
                result.success(true)
            }
            "openAppSettings" -> {
                openAppSettings()
                result.success(true)
            }
            "openStorageSettings" -> {
                openStorageSettings()
                result.success(true)
            }
            "startAdvertising" -> {
                val deviceName = call.argument<String>("deviceName")?.takeIf { it.isNotBlank() }
                    ?: sessionDeviceName
                startAdvertising(deviceName, result)
            }
            "startDiscovery" -> startDiscovery(result)
            "connectToEndpoint" -> {
                val endpointId = call.argument<String>("endpointId")
                val filePath = call.argument<String>("filePath")
                val senderName = call.argument<String>("senderName")?.takeIf { it.isNotBlank() }
                    ?: sessionDeviceName
                val offerJson = call.argument<String>("offerJson")
                if (endpointId.isNullOrBlank() || filePath.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "endpointId and filePath are required", null)
                    return
                }
                connectAndSend(endpointId, filePath, senderName, offerJson, result)
            }
            "acceptConnection" -> {
                val endpointId = call.argument<String>("endpointId")
                if (endpointId.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "endpointId is required", null)
                    return
                }
                val gen = sessionGeneration
                connectionsClient.acceptConnection(endpointId, payloadCallback)
                    .addOnSuccessListener {
                        if (gen == sessionGeneration) result.success(true)
                    }
                    .addOnFailureListener { e ->
                        if (gen == sessionGeneration) {
                            result.error(
                                "ACCEPT_FAILED",
                                e.message ?: "Could not accept connection",
                                mapOf("statusCode" to extractStatusCode(e))
                            )
                        }
                    }
            }
            "respondToOffer" -> {
                val endpointId = call.argument<String>("endpointId")
                val accept = call.argument<Boolean>("accept") ?: false
                if (endpointId.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "endpointId is required", null)
                    return
                }
                respondToOffer(endpointId, accept, result)
            }
            "rejectConnection" -> {
                val endpointId = call.argument<String>("endpointId")
                if (!endpointId.isNullOrBlank()) {
                    connectionsClient.rejectConnection(endpointId)
                }
                stopAll()
                result.success(true)
            }
            "cancelTransfer" -> {
                val pid = activePayloadId
                if (pid != null) {
                    connectionsClient.cancelPayload(pid)
                }
                stopAll()
                result.success(true)
            }
            "stopAll" -> {
                stopAll()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun buildSessionDeviceName(): String {
        val rawModel = (Build.MODEL ?: "").trim()
        val rawMfg = (Build.MANUFACTURER ?: "").trim()
        val base = when {
            rawModel.isNotEmpty() && rawMfg.isNotEmpty() &&
                !rawModel.startsWith(rawMfg, ignoreCase = true) ->
                "${rawMfg.replaceFirstChar { it.uppercase() }} $rawModel"
            rawModel.isNotEmpty() -> rawModel
            else -> "Android Phone"
        }
        val clean = base.replace(Regex("[^A-Za-z0-9 ._-]"), "").trim().take(18).ifEmpty { "Android Phone" }
        val suffix = Random.nextInt(1000, 10000)
        return "$clean · $suffix"
    }

    private fun requiredPermissions(): List<String> {
        val perms = ArrayList<String>()
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> {
                perms.add(Manifest.permission.NEARBY_WIFI_DEVICES)
                perms.add(Manifest.permission.BLUETOOTH_SCAN)
                perms.add(Manifest.permission.BLUETOOTH_ADVERTISE)
                perms.add(Manifest.permission.BLUETOOTH_CONNECT)
            }
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
                perms.add(Manifest.permission.BLUETOOTH_SCAN)
                perms.add(Manifest.permission.BLUETOOTH_ADVERTISE)
                perms.add(Manifest.permission.BLUETOOTH_CONNECT)
                perms.add(Manifest.permission.ACCESS_FINE_LOCATION)
            }
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> {
                perms.add(Manifest.permission.ACCESS_FINE_LOCATION)
            }
            else -> {
                // Android 7-9 (API 24-28): Nearby Connections requires at least COARSE_LOCATION,
                // and requesting FINE_LOCATION grants both COARSE and FINE cleanly.
                perms.add(Manifest.permission.ACCESS_FINE_LOCATION)
                perms.add(Manifest.permission.ACCESS_COARSE_LOCATION)
            }
        }
        return perms
    }

    private fun isLocationServicesEnabled(): Boolean {
        return try {
            val lm = activity.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                lm?.isLocationEnabled == true
            } else {
                @Suppress("DEPRECATION")
                val mode = Settings.Secure.getInt(
                    activity.contentResolver,
                    Settings.Secure.LOCATION_MODE,
                    Settings.Secure.LOCATION_MODE_OFF
                )
                mode != Settings.Secure.LOCATION_MODE_OFF
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun availableCacheBytes(): Long {
        return try {
            StatFs(activity.cacheDir.absolutePath).availableBytes
        } catch (_: Exception) {
            -1L
        }
    }

    private fun checkEnvironment(): Map<String, Any> {
        val gmsStatus = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity)
        val hasGms = gmsStatus == ConnectionResult.SUCCESS

        val btManager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val btAdapter = try {
            btManager?.adapter
        } catch (_: SecurityException) {
            null
        }
        val hasBluetoothHardware = btAdapter != null ||
            activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH)
        val isBluetoothEnabled = try {
            btAdapter?.isEnabled == true
        } catch (_: SecurityException) {
            false
        }

        val hasWifiHardware = activity.packageManager.hasSystemFeature(PackageManager.FEATURE_WIFI)
        val wifiManager = activity.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val isWifiEnabled = try {
            wifiManager?.isWifiEnabled == true
        } catch (_: SecurityException) {
            false
        }

        val isLocationRequired = Build.VERSION.SDK_INT <= Build.VERSION_CODES.S_V2
        val isLocationEnabled = if (isLocationRequired) isLocationServicesEnabled() else true

        val missingPerms = requiredPermissions().filter {
            ContextCompat.checkSelfPermission(activity, it) != PackageManager.PERMISSION_GRANTED
        }

        val prefs = activity.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val requestedOnce = prefs.getBoolean(KEY_PERMS_REQUESTED_ONCE, false)
        val permissionState = when {
            missingPerms.isEmpty() -> "granted"
            !requestedOnce -> "notRequested"
            missingPerms.any { ActivityCompat.shouldShowRequestPermissionRationale(activity, it) } -> "denied"
            else -> "permanentlyDenied"
        }

        return mapOf(
            "hasGms" to hasGms,
            "hasBluetoothHardware" to hasBluetoothHardware,
            "isBluetoothEnabled" to isBluetoothEnabled,
            "hasWifiHardware" to hasWifiHardware,
            "isWifiEnabled" to isWifiEnabled,
            "isLocationRequired" to isLocationRequired,
            "isLocationEnabled" to isLocationEnabled,
            "hasPermissions" to missingPerms.isEmpty(),
            "missingPermissions" to missingPerms,
            "permissionState" to permissionState,
            "availableStorageBytes" to availableCacheBytes(),
            "sdkInt" to Build.VERSION.SDK_INT,
            "sessionDeviceName" to sessionDeviceName
        )
    }

    private fun requestPermissions(result: MethodChannel.Result) {
        val missing = requiredPermissions().filter {
            ContextCompat.checkSelfPermission(activity, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        activity.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_PERMS_REQUESTED_ONCE, true)
            .apply()
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(activity, missing.toTypedArray(), REQUEST_CODE_NEARBY_PERMS)
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE_NEARBY_PERMS) return false
        val pending = pendingPermissionResult
        pendingPermissionResult = null
        val allGranted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pending?.success(allGranted)
        return true
    }

    private fun requestEnableBluetooth(result: MethodChannel.Result) {
        try {
            val intent = Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE)
            pendingEnableBtResult = result
            activity.startActivityForResult(intent, REQUEST_CODE_ENABLE_BT)
        } catch (_: SecurityException) {
            pendingEnableBtResult = null
            openBluetoothSettingsFallback()
            result.success(false)
        } catch (_: Exception) {
            pendingEnableBtResult = null
            openBluetoothSettingsFallback()
            result.success(false)
        }
    }

    private fun openBluetoothSettingsFallback() {
        try {
            activity.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
        } catch (_: Exception) {}
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST_CODE_ENABLE_BT) return false
        val pending = pendingEnableBtResult
        pendingEnableBtResult = null
        pending?.success(resultCode == Activity.RESULT_OK)
        return true
    }

    private fun openWifiSettings() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                activity.startActivity(Intent(Settings.Panel.ACTION_WIFI))
            } else {
                activity.startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
            }
        } catch (_: Exception) {
            try {
                activity.startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
            } catch (_: Exception) {}
        }
    }

    private fun openLocationSettings() {
        try {
            activity.startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
        } catch (_: Exception) {}
    }

    private fun openAppSettings() {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", activity.packageName, null)
            }
            activity.startActivity(intent)
        } catch (_: Exception) {}
    }

    private fun openStorageSettings() {
        try {
            activity.startActivity(Intent(Settings.ACTION_INTERNAL_STORAGE_SETTINGS))
        } catch (_: Exception) {
            try {
                activity.startActivity(Intent(Settings.ACTION_SETTINGS))
            } catch (_: Exception) {}
        }
    }

    private fun extractStatusCode(e: Exception?): Int? {
        return (e as? ApiException)?.statusCode
    }

    private fun startAdvertising(deviceName: String, result: MethodChannel.Result) {
        stopAll()
        val gen = ++sessionGeneration
        val options = AdvertisingOptions.Builder()
            .setStrategy(Strategy.P2P_POINT_TO_POINT)
            .build()
        connectionsClient.startAdvertising(deviceName, SERVICE_ID, connectionLifecycleCallback, options)
            .addOnSuccessListener {
                if (gen == sessionGeneration) {
                    result.success(true)
                }
            }
            .addOnFailureListener { e ->
                if (gen == sessionGeneration) {
                    result.error(
                        "ADVERTISE_FAILED",
                        e.message ?: "Advertising failed",
                        mapOf("statusCode" to extractStatusCode(e))
                    )
                }
            }
    }

    private fun startDiscovery(result: MethodChannel.Result) {
        stopAll()
        val gen = ++sessionGeneration
        val options = DiscoveryOptions.Builder()
            .setStrategy(Strategy.P2P_POINT_TO_POINT)
            .build()
        connectionsClient.startDiscovery(SERVICE_ID, endpointDiscoveryCallback, options)
            .addOnSuccessListener {
                if (gen == sessionGeneration) {
                    result.success(true)
                }
            }
            .addOnFailureListener { e ->
                if (gen == sessionGeneration) {
                    result.error(
                        "DISCOVERY_FAILED",
                        e.message ?: "Discovery failed",
                        mapOf("statusCode" to extractStatusCode(e))
                    )
                }
            }
    }

    private fun connectAndSend(
        endpointId: String,
        filePath: String,
        senderName: String,
        offerJson: String?,
        result: MethodChannel.Result
    ) {
        val file = File(filePath)
        if (!file.exists() || file.length() <= 0L) {
            result.error("FILE_MISSING", "Package file does not exist", null)
            return
        }
        if (file.length() > MAX_TRANSFER_BYTES) {
            result.error("FILE_TOO_LARGE", "Package exceeds 250 MB transfer limit", null)
            return
        }
        val gen = sessionGeneration
        pendingSendFile = file
        pendingSendOfferJson = offerJson
        awaitingOfferConsent = !offerJson.isNullOrBlank()
        scheduleConnectTimeout(endpointId, gen)
        connectionsClient.requestConnection(senderName, endpointId, connectionLifecycleCallback)
            .addOnSuccessListener {
                if (gen == sessionGeneration) result.success(true)
            }
            .addOnFailureListener { e ->
                if (gen != sessionGeneration) return@addOnFailureListener
                cancelTimeout()
                pendingSendFile = null
                pendingSendOfferJson = null
                awaitingOfferConsent = false
                result.error(
                    "CONNECT_FAILED",
                    e.message ?: "Connection failed",
                    mapOf("statusCode" to extractStatusCode(e))
                )
            }
    }

    private fun respondToOffer(endpointId: String, accept: Boolean, result: MethodChannel.Result) {
        val gen = sessionGeneration
        val json = JSONObject().apply {
            put("kind", if (accept) "accept" else "decline")
        }.toString()
        val payload = Payload.fromBytes(json.toByteArray(Charsets.UTF_8))
        connectionsClient.sendPayload(endpointId, payload)
            .addOnSuccessListener {
                if (gen != sessionGeneration) return@addOnSuccessListener
                if (!accept) {
                    stopAll()
                }
                result.success(true)
            }
            .addOnFailureListener { e ->
                if (gen != sessionGeneration) return@addOnFailureListener
                stopAll()
                result.error(
                    "OFFER_RESPONSE_FAILED",
                    e.message ?: "Failed to respond to offer",
                    mapOf("statusCode" to extractStatusCode(e))
                )
            }
    }

    private fun scheduleConnectTimeout(endpointId: String, gen: Long, timeoutMs: Long = CONNECT_TIMEOUT_MS) {
        cancelTimeout()
        val runnable = Runnable {
            if (gen != sessionGeneration) return@Runnable
            emitEvent(
                "error",
                mapOf(
                    "code" to "CONNECTION_TIMEOUT",
                    "statusCode" to ConnectionsStatusCodes.STATUS_ERROR,
                    "message" to "Connection timed out."
                )
            )
            connectionsClient.disconnectFromEndpoint(endpointId)
            stopAll()
        }
        timeoutRunnable = runnable
        mainHandler.postDelayed(runnable, timeoutMs)
    }

    private fun cancelTimeout() {
        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        timeoutRunnable = null
    }

    private val endpointDiscoveryCallback = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(endpointId: String, info: DiscoveredEndpointInfo) {
            emitEvent(
                "endpointFound",
                mapOf(
                    "endpointId" to endpointId,
                    "endpointName" to info.endpointName
                )
            )
        }

        override fun onEndpointLost(endpointId: String) {
            emitEvent("endpointLost", mapOf("endpointId" to endpointId))
        }
    }

    private val connectionLifecycleCallback = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpointId: String, info: ConnectionInfo) {
            val gen = sessionGeneration
            cancelTimeout()
            activeEndpointId = endpointId
            emitEvent(
                "connectionInitiated",
                mapOf(
                    "endpointId" to endpointId,
                    "endpointName" to info.endpointName,
                    "authDigits" to info.authenticationDigits,
                    "isIncoming" to info.isIncomingConnection,
                    "generation" to gen
                )
            )
        }

        override fun onConnectionResult(endpointId: String, resolution: ConnectionResolution) {
            val gen = sessionGeneration
            cancelTimeout()
            val statusCode = resolution.status.statusCode
            if (!resolution.status.isSuccess) {
                emitEvent(
                    "connectionFailed",
                    mapOf(
                        "endpointId" to endpointId,
                        "statusCode" to statusCode,
                        "code" to mapStatusCodeToErrorKey(statusCode),
                        "message" to (resolution.status.statusMessage ?: "Connection failed")
                    )
                )
                stopAll()
                return
            }

            connectionsClient.stopDiscovery()
            connectionsClient.stopAdvertising()
            emitEvent("connected", mapOf("endpointId" to endpointId))

            val fileToSend = pendingSendFile
            val offerJson = pendingSendOfferJson
            if (fileToSend != null) {
                if (!offerJson.isNullOrBlank()) {
                    awaitingOfferConsent = true
                    scheduleConnectTimeout(endpointId, gen, OFFER_TIMEOUT_MS)
                    val offerPayload = Payload.fromBytes(offerJson.toByteArray(Charsets.UTF_8))
                    connectionsClient.sendPayload(endpointId, offerPayload)
                        .addOnFailureListener { e ->
                            if (gen != sessionGeneration) return@addOnFailureListener
                            emitEvent(
                                "error",
                                mapOf(
                                    "code" to "TRANSFER_INTERRUPTED",
                                    "statusCode" to extractStatusCode(e),
                                    "message" to (e.message ?: "Failed to send offer")
                                )
                            )
                            stopAll()
                        }
                } else {
                    sendPendingFilePayload(endpointId, gen)
                }
            }
        }

        override fun onDisconnected(endpointId: String) {
            cancelTimeout()
            emitEvent("disconnected", mapOf("endpointId" to endpointId))
            activeEndpointId = null
            activePayloadId = null
            pendingSendFile = null
            pendingSendOfferJson = null
            awaitingOfferConsent = false
        }
    }

    private fun sendPendingFilePayload(endpointId: String, gen: Long) {
        val fileToSend = pendingSendFile ?: return
        pendingSendFile = null
        pendingSendOfferJson = null
        awaitingOfferConsent = false
        val payload = Payload.fromFile(fileToSend)
        activePayloadId = payload.id
        connectionsClient.sendPayload(endpointId, payload)
            .addOnFailureListener { e ->
                if (gen != sessionGeneration) return@addOnFailureListener
                emitEvent(
                    "error",
                    mapOf(
                        "code" to "TRANSFER_INTERRUPTED",
                        "statusCode" to extractStatusCode(e),
                        "message" to (e.message ?: "Failed to send file")
                    )
                )
                stopAll()
            }
    }

    private fun mapStatusCodeToErrorKey(statusCode: Int): String {
        return when (statusCode) {
            ConnectionsStatusCodes.STATUS_CONNECTION_REJECTED -> "CONNECTION_REJECTED"
            ConnectionsStatusCodes.STATUS_ENDPOINT_UNKNOWN -> "STALE_ENDPOINT"
            8007 -> "RADIO_ERROR"
            8034, 8036 -> "MISSING_PERMISSION"
            else -> "CONNECTION_FAILED"
        }
    }

    private val payloadCallback = object : PayloadCallback() {
        override fun onPayloadReceived(endpointId: String, payload: Payload) {
            val gen = sessionGeneration
            if (payload.type == Payload.Type.BYTES) {
                val raw = payload.asBytes()?.toString(Charsets.UTF_8) ?: return
                try {
                    val json = JSONObject(raw)
                    when (json.optString("kind")) {
                        "offer" -> {
                            emitEvent(
                                "transferOffer",
                                mapOf(
                                    "endpointId" to endpointId,
                                    "title" to json.optString("title", "Shared Content"),
                                    "packageType" to json.optString("packageType", "card"),
                                    "cardCount" to json.optInt("cardCount", 0),
                                    "folderCount" to json.optInt("folderCount", 0),
                                    "mediaCount" to json.optInt("mediaCount", 0),
                                    "sizeBytes" to json.optLong("sizeBytes", 0L),
                                    "formatVersion" to json.optInt("formatVersion", 1)
                                )
                            )
                        }
                        "accept" -> {
                            if (awaitingOfferConsent && gen == sessionGeneration) {
                                cancelTimeout()
                                emitEvent("offerAccepted", mapOf("endpointId" to endpointId))
                                sendPendingFilePayload(endpointId, gen)
                            }
                        }
                        "decline" -> {
                            if (gen == sessionGeneration) {
                                cancelTimeout()
                                emitEvent("transferDeclined", mapOf("endpointId" to endpointId))
                                stopAll()
                            }
                        }
                    }
                } catch (_: Exception) {
                    // Ignore malformed control payload
                }
                return
            }
            if (payload.type == Payload.Type.FILE) {
                activePayloadId = payload.id
                incomingFilePayloads[payload.id] = payload
            }
        }

        override fun onPayloadTransferUpdate(endpointId: String, update: PayloadTransferUpdate) {
            val total = update.totalBytes
            val transferred = update.bytesTransferred
            when (update.status) {
                PayloadTransferUpdate.Status.IN_PROGRESS -> {
                    if (total > MAX_TRANSFER_BYTES) {
                        connectionsClient.cancelPayload(update.payloadId)
                        incomingFilePayloads.remove(update.payloadId)
                        emitEvent(
                            "error",
                            mapOf(
                                "code" to "FILE_TOO_LARGE",
                                "message" to "Incoming transfer exceeds 250 MB limit."
                            )
                        )
                        stopAll()
                        return
                    }
                    // Skip progress updates for tiny control BYTES payloads when total <= 0
                    if (incomingFilePayloads.containsKey(update.payloadId) || activePayloadId == update.payloadId) {
                        emitEvent(
                            "transferProgress",
                            mapOf(
                                "bytesTransferred" to transferred,
                                "totalBytes" to total
                            )
                        )
                    }
                }
                PayloadTransferUpdate.Status.SUCCESS -> {
                    val receivedPayload = incomingFilePayloads.remove(update.payloadId)
                    if (receivedPayload != null) {
                        try {
                            val staged = copyPayloadToStaging(receivedPayload)
                            emitEvent(
                                "fileReceived",
                                mapOf(
                                    "filePath" to staged.absolutePath,
                                    "sizeBytes" to staged.length()
                                )
                            )
                        } catch (e: Exception) {
                            val isSpace = e.message?.contains("ENOSPC", ignoreCase = true) == true ||
                                e.message?.contains("space", ignoreCase = true) == true
                            emitEvent(
                                "error",
                                mapOf(
                                    "code" to if (isSpace) "INSUFFICIENT_STORAGE" else "INVALID_RECEIVED_FILE",
                                    "message" to (e.message ?: "Failed to stage received file")
                                )
                            )
                        } finally {
                            stopAll()
                        }
                    } else if (activePayloadId == update.payloadId) {
                        emitEvent("sendCompleted")
                        stopAll()
                    }
                }
                PayloadTransferUpdate.Status.FAILURE,
                PayloadTransferUpdate.Status.CANCELED -> {
                    val wasTracked = incomingFilePayloads.remove(update.payloadId) != null ||
                        activePayloadId == update.payloadId
                    if (wasTracked) {
                        emitEvent(
                            "transferFailed",
                            mapOf(
                                "status" to if (update.status == PayloadTransferUpdate.Status.CANCELED) "canceled" else "failure"
                            )
                        )
                        stopAll()
                    }
                }
            }
        }
    }

    private fun copyPayloadToStaging(payload: Payload): File {
        val stagingDir = File(activity.cacheDir, "nearby_received")
        if (!stagingDir.exists()) {
            stagingDir.mkdirs()
        }
        val outFile = File(stagingDir, "nearby_pkg_${System.currentTimeMillis()}.zip")
        val pfd = payload.asFile()?.asParcelFileDescriptor()
        if (pfd != null) {
            pfd.use { descriptor ->
                android.os.ParcelFileDescriptor.AutoCloseInputStream(descriptor).use { input ->
                    FileOutputStream(outFile).use { output ->
                        val buffer = ByteArray(64 * 1024)
                        var total = 0L
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            total += read
                            if (total > MAX_TRANSFER_BYTES) {
                                outFile.delete()
                                throw Exception("Received file exceeds 250 MB limit")
                            }
                            output.write(buffer, 0, read)
                        }
                    }
                }
            }
            return outFile
        }
        val uri = payload.asFile()?.asUri()
            ?: throw Exception("Missing received file descriptor and URI")
        activity.contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(outFile).use { output ->
                val buffer = ByteArray(64 * 1024)
                var total = 0L
                while (true) {
                    val read = input.read(buffer)
                    if (read == -1) break
                    total += read
                    if (total > MAX_TRANSFER_BYTES) {
                        outFile.delete()
                        throw Exception("Received file exceeds 250 MB limit")
                    }
                    output.write(buffer, 0, read)
                }
                output.flush()
            }
        } ?: throw Exception("Cannot open received content URI")
        return outFile
    }

    fun stopAll() {
        sessionGeneration++
        cancelTimeout()
        pendingSendFile = null
        pendingSendOfferJson = null
        awaitingOfferConsent = false
        incomingFilePayloads.clear()
        activePayloadId = null
        activeEndpointId?.let { connectionsClient.disconnectFromEndpoint(it) }
        activeEndpointId = null
        connectionsClient.stopAdvertising()
        connectionsClient.stopDiscovery()
        connectionsClient.stopAllEndpoints()
    }
}
