package com.example.simple_aac_app

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.ConnectionsClient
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
import java.io.File
import java.io.FileOutputStream

/**
 * Lightweight native Google Nearby Connections manager using Strategy.P2P_POINT_TO_POINT.
 * Handles only transport: discovery, advertising, auth-code confirmation, and file-backed payload transfer.
 */
class NearbySharingManager(
    private val activity: Activity
) : EventChannel.StreamHandler {

    companion object {
        const val SERVICE_ID = "lk.yasas.simpleaac.nearby"
        const val REQUEST_CODE_NEARBY_PERMS = 9483
        const val MAX_TRANSFER_BYTES = 250L * 1024L * 1024L
        const val CONNECT_TIMEOUT_MS = 30_000L
    }

    private val connectionsClient: ConnectionsClient by lazy {
        Nearby.getConnectionsClient(activity)
    }
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    private var activeEndpointId: String? = null
    private var activePayloadId: Long? = null
    private var pendingSendFile: File? = null
    private val incomingFilePayloads = HashMap<Long, Payload>()
    private var timeoutRunnable: Runnable? = null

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
            "startAdvertising" -> {
                val deviceName = call.argument<String>("deviceName") ?: "Simple AAC Device"
                startAdvertising(deviceName, result)
            }
            "startDiscovery" -> startDiscovery(result)
            "connectToEndpoint" -> {
                val endpointId = call.argument<String>("endpointId")
                val filePath = call.argument<String>("filePath")
                val senderName = call.argument<String>("senderName") ?: "Simple AAC Device"
                if (endpointId.isNullOrBlank() || filePath.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "endpointId and filePath are required", null)
                    return
                }
                connectAndSend(endpointId, filePath, senderName, result)
            }
            "acceptConnection" -> {
                val endpointId = call.argument<String>("endpointId")
                if (endpointId.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "endpointId is required", null)
                    return
                }
                connectionsClient.acceptConnection(endpointId, payloadCallback)
                    .addOnSuccessListener { result.success(true) }
                    .addOnFailureListener { e -> result.error("ACCEPT_FAILED", e.message, null) }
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

    private fun requiredPermissions(): List<String> {
        val perms = ArrayList<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            perms.add(Manifest.permission.NEARBY_WIFI_DEVICES)
            perms.add(Manifest.permission.BLUETOOTH_SCAN)
            perms.add(Manifest.permission.BLUETOOTH_ADVERTISE)
            perms.add(Manifest.permission.BLUETOOTH_CONNECT)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            perms.add(Manifest.permission.BLUETOOTH_SCAN)
            perms.add(Manifest.permission.BLUETOOTH_ADVERTISE)
            perms.add(Manifest.permission.BLUETOOTH_CONNECT)
            perms.add(Manifest.permission.ACCESS_FINE_LOCATION)
        } else {
            perms.add(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        return perms
    }

    private fun checkEnvironment(): Map<String, Any> {
        val gmsStatus = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity)
        val hasGms = gmsStatus == ConnectionResult.SUCCESS
        val btManager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val isBluetoothEnabled = try {
            btManager?.adapter?.isEnabled == true
        } catch (_: SecurityException) {
            false
        }
        val wifiManager = activity.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val isWifiEnabled = try {
            wifiManager?.isWifiEnabled == true
        } catch (_: SecurityException) {
            false
        }
        val missingPerms = requiredPermissions().filter {
            ContextCompat.checkSelfPermission(activity, it) != PackageManager.PERMISSION_GRANTED
        }
        return mapOf(
            "hasGms" to hasGms,
            "isBluetoothEnabled" to isBluetoothEnabled,
            "isWifiEnabled" to isWifiEnabled,
            "hasPermissions" to missingPerms.isEmpty(),
            "missingPermissions" to missingPerms,
            "sdkInt" to Build.VERSION.SDK_INT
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

    private fun startAdvertising(deviceName: String, result: MethodChannel.Result) {
        stopAll()
        val options = AdvertisingOptions.Builder()
            .setStrategy(Strategy.P2P_POINT_TO_POINT)
            .build()
        connectionsClient.startAdvertising(deviceName, SERVICE_ID, connectionLifecycleCallback, options)
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { e -> result.error("ADVERTISE_FAILED", e.message, null) }
    }

    private fun startDiscovery(result: MethodChannel.Result) {
        stopAll()
        val options = DiscoveryOptions.Builder()
            .setStrategy(Strategy.P2P_POINT_TO_POINT)
            .build()
        connectionsClient.startDiscovery(SERVICE_ID, endpointDiscoveryCallback, options)
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { e -> result.error("DISCOVERY_FAILED", e.message, null) }
    }

    private fun connectAndSend(
        endpointId: String,
        filePath: String,
        senderName: String,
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
        pendingSendFile = file
        scheduleConnectTimeout(endpointId)
        connectionsClient.requestConnection(senderName, endpointId, connectionLifecycleCallback)
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { e ->
                cancelTimeout()
                pendingSendFile = null
                result.error("CONNECT_FAILED", e.message, null)
            }
    }

    private fun scheduleConnectTimeout(endpointId: String) {
        cancelTimeout()
        val runnable = Runnable {
            emitEvent("error", mapOf("message" to "Connection timed out. Please try again."))
            connectionsClient.disconnectFromEndpoint(endpointId)
            stopAll()
        }
        timeoutRunnable = runnable
        mainHandler.postDelayed(runnable, CONNECT_TIMEOUT_MS)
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
            cancelTimeout()
            activeEndpointId = endpointId
            emitEvent(
                "connectionInitiated",
                mapOf(
                    "endpointId" to endpointId,
                    "endpointName" to info.endpointName,
                    "authDigits" to info.authenticationDigits,
                    "isIncoming" to info.isIncomingConnection
                )
            )
        }

        override fun onConnectionResult(endpointId: String, resolution: ConnectionResolution) {
            cancelTimeout()
            if (!resolution.status.isSuccess) {
                emitEvent(
                    "connectionRejected",
                    mapOf("endpointId" to endpointId, "message" to "Connection was not accepted.")
                )
                stopAll()
                return
            }

            connectionsClient.stopDiscovery()
            connectionsClient.stopAdvertising()
            emitEvent("connected", mapOf("endpointId" to endpointId))

            val fileToSend = pendingSendFile
            if (fileToSend != null) {
                pendingSendFile = null
                val payload = Payload.fromFile(fileToSend)
                activePayloadId = payload.id
                connectionsClient.sendPayload(endpointId, payload)
                    .addOnFailureListener { e ->
                        emitEvent("error", mapOf("message" to "Failed to send file: ${e.message}"))
                        stopAll()
                    }
            }
        }

        override fun onDisconnected(endpointId: String) {
            cancelTimeout()
            emitEvent("disconnected", mapOf("endpointId" to endpointId))
            activeEndpointId = null
            activePayloadId = null
        }
    }

    private val payloadCallback = object : PayloadCallback() {
        override fun onPayloadReceived(endpointId: String, payload: Payload) {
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
                        emitEvent("error", mapOf("message" to "Incoming transfer exceeds 250 MB limit."))
                        stopAll()
                        return
                    }
                    emitEvent(
                        "transferProgress",
                        mapOf(
                            "bytesTransferred" to transferred,
                            "totalBytes" to total
                        )
                    )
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
                            emitEvent("error", mapOf("message" to "Failed to stage received file: ${e.message}"))
                        } finally {
                            stopAll()
                        }
                    } else {
                        // Sender side completed
                        emitEvent("sendCompleted")
                        stopAll()
                    }
                }
                PayloadTransferUpdate.Status.FAILURE,
                PayloadTransferUpdate.Status.CANCELED -> {
                    incomingFilePayloads.remove(update.payloadId)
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
                input.copyTo(output)
            }
        } ?: throw Exception("Cannot open received content URI")
        return outFile
    }

    fun stopAll() {
        cancelTimeout()
        pendingSendFile = null
        incomingFilePayloads.clear()
        activePayloadId = null
        activeEndpointId = null
        try {
            connectionsClient.stopDiscovery()
            connectionsClient.stopAdvertising()
            connectionsClient.stopAllEndpoints()
        } catch (_: Exception) {}
    }
}
