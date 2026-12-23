package com.fuselage.lars_frontend

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

/** Bluetooth Classic serial connection used by the Android app. */
class BluetoothLink(
    private val activity: FlutterActivity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    companion object {
        private const val PERMISSION_REQUEST = 4107
        private val SPP_UUID: UUID =
            UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }

    private val methods = MethodChannel(messenger, "lars/bluetooth")
    private val events = EventChannel(messenger, "lars/bluetooth/events")
    private val main = Handler(Looper.getMainLooper())
    private val connections = Executors.newCachedThreadPool()
    private val writes = Executors.newSingleThreadExecutor()
    private val lock = Any()

    private var eventSink: EventChannel.EventSink? = null
    private var permissionResult: MethodChannel.Result? = null
    private var socket: BluetoothSocket? = null
    private var connectionId: Int? = null
    private var generation = 0
    private var disposed = false

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        eventSink = sink
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "requestPermission" -> requestPermission(result)
                "pairedDevices" -> listPairedDevices(result)
                "connect" -> {
                    val address = call.argument<String>("address")
                    val id = call.argument<Int>("connectionId")
                    if (address == null || id == null) {
                        result.error("invalid_argument", "Bluetooth device is missing.", null)
                    } else {
                        connect(address, id, result)
                    }
                }
                "write" -> write(call, result)
                "disconnect" -> {
                    val id = call.argument<Int>("connectionId")
                    if (id == null || synchronized(lock) { connectionId == id }) {
                        closeConnection()
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (error: SecurityException) {
            result.error("permission_denied", "Allow Bluetooth access to connect to the operator.", null)
        } catch (error: Exception) {
            result.error("bluetooth_error", error.message ?: "Bluetooth connection failed.", null)
        }
    }

    private fun adapter(): BluetoothAdapter? {
        val manager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter
    }

    private fun hasPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_CONNECT) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasPermission()) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("permission_pending", "Bluetooth permission request is already open.", null)
            return
        }
        permissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.BLUETOOTH_CONNECT),
            PERMISSION_REQUEST,
        )
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        val pending = permissionResult
        permissionResult = null
        pending?.success(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
        return true
    }

    private fun requireEnabledAdapter(): BluetoothAdapter {
        if (!hasPermission()) {
            throw SecurityException("Bluetooth permission denied")
        }
        val bluetooth = adapter() ?: throw IOException("This phone does not support Bluetooth.")
        if (!bluetooth.isEnabled) {
            throw IOException("Turn on Bluetooth, then press Connect again.")
        }
        return bluetooth
    }

    private fun listPairedDevices(result: MethodChannel.Result) {
        val devices = requireEnabledAdapter().bondedDevices.map { device ->
            mapOf("name" to (device.name ?: "Bluetooth device"), "address" to device.address)
        }.sortedByDescending { device ->
            device["name"]?.contains("T12", ignoreCase = true) == true
        }
        result.success(devices)
    }

    private fun connect(address: String, id: Int, result: MethodChannel.Result) {
        val bluetooth = requireEnabledAdapter()
        closeConnection()
        val attempt = synchronized(lock) {
            connectionId = id
            generation
        }
        val device = bluetooth.getRemoteDevice(address)

        connections.execute {
            var connected: BluetoothSocket? = null
            var failure: Exception? = null
            try {
                connected = openSocket(device, attempt)
            } catch (error: Exception) {
                failure = error
            }

            val accepted = synchronized(lock) {
                if (disposed || generation != attempt || connected == null) {
                    false
                } else {
                    socket = connected
                    true
                }
            }
            if (!accepted) {
                closeSocket(connected)
                main.post {
                    result.error(
                        "connection_failed",
                        failure?.message ?: "Bluetooth connection was cancelled.",
                        null,
                    )
                }
                return@execute
            }

            main.post { result.success(null) }
            readSocket(connected!!, id, attempt)
        }
    }

    private fun openSocket(device: BluetoothDevice, attempt: Int): BluetoothSocket {
        var lastError: Exception? = null
        for (secure in listOf(true, false)) {
            if (synchronized(lock) { disposed || generation != attempt }) {
                throw IOException("Bluetooth connection was cancelled.")
            }
            val candidate = if (secure) {
                device.createRfcommSocketToServiceRecord(SPP_UUID)
            } else {
                device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
            }
            val active = synchronized(lock) {
                if (disposed || generation != attempt) {
                    false
                } else {
                    socket = candidate
                    true
                }
            }
            if (!active) {
                closeSocket(candidate)
                throw IOException("Bluetooth connection was cancelled.")
            }
            val timeout = Runnable { closeSocket(candidate) }
            main.postDelayed(timeout, 8000)
            try {
                candidate.connect()
                return candidate
            } catch (error: Exception) {
                lastError = error
                closeSocket(candidate)
            } finally {
                main.removeCallbacks(timeout)
            }
        }
        throw lastError ?: IOException("Could not connect to the Bluetooth device.")
    }

    private fun readSocket(connected: BluetoothSocket, id: Int, attempt: Int) {
        val buffer = ByteArray(4096)
        try {
            val input = connected.inputStream
            while (synchronized(lock) { !disposed && generation == attempt }) {
                val count = input.read(buffer)
                if (count < 0) break
                if (count == 0) continue
                val bytes = buffer.copyOf(count)
                main.post {
                    if (synchronized(lock) { !disposed && generation == attempt }) {
                        eventSink?.success(
                            mapOf("connectionId" to id, "type" to "data", "bytes" to bytes),
                        )
                    }
                }
            }
        } catch (_: IOException) {
            // Closing the socket interrupts a blocked read.
        } finally {
            closeSocket(connected)
            main.post {
                if (synchronized(lock) { !disposed && generation == attempt }) {
                    synchronized(lock) {
                        if (socket === connected) socket = null
                    }
                    eventSink?.success(
                        mapOf("connectionId" to id, "type" to "disconnected"),
                    )
                }
            }
        }
    }

    private fun write(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        val id = call.argument<Int>("connectionId")
        val target = synchronized(lock) {
            if (id != null && id == connectionId) socket else null
        }
        if (bytes == null || target == null || !target.isConnected) {
            result.error("not_connected", "Bluetooth is not connected.", null)
            return
        }
        writes.execute {
            try {
                target.outputStream.write(bytes)
                target.outputStream.flush()
                main.post { result.success(null) }
            } catch (error: IOException) {
                main.post {
                    result.error("write_failed", error.message ?: "Bluetooth write failed.", null)
                }
            }
        }
    }

    private fun closeConnection() {
        val previous = synchronized(lock) {
            generation += 1
            connectionId = null
            val current = socket
            socket = null
            current
        }
        closeSocket(previous)
    }

    private fun closeSocket(target: BluetoothSocket?) {
        try {
            target?.close()
        } catch (_: IOException) {
            // The socket is already closed.
        }
    }

    fun dispose() {
        synchronized(lock) { disposed = true }
        closeConnection()
        permissionResult?.success(false)
        permissionResult = null
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        eventSink = null
        connections.shutdownNow()
        writes.shutdownNow()
    }
}
