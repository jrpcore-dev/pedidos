package com.example.app_notas

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Puente Bluetooth clásico (SPP) para impresoras térmicas de tickets.
 *
 * - MethodChannel "pgprint/bluetooth": permisos, emparejados, conectar, imprimir.
 * - EventChannel "pgprint/bluetooth/busqueda": dispositivos encontrados en vivo.
 */
class MainActivity : FlutterActivity() {
    private val canalMetodos = "pgprint/bluetooth"
    private val canalBusqueda = "pgprint/bluetooth/busqueda"
    private val uuidSpp: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val codigoPermisos = 4711
    private val codigoActivar = 4712

    private val hilo = Executors.newSingleThreadExecutor()
    private val principal = Handler(Looper.getMainLooper())

    @Volatile
    private var socket: BluetoothSocket? = null
    private var resultadoPermisos: MethodChannel.Result? = null
    private var resultadoActivar: MethodChannel.Result? = null
    private var receptorBusqueda: BroadcastReceiver? = null

    private val adaptador: BluetoothAdapter?
        get() = (getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val mensajero = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(mensajero, canalMetodos).setMethodCallHandler { call, result ->
            when (call.method) {
                "estado" -> result.success(
                    mapOf(
                        "soportado" to (adaptador != null),
                        "activo" to (adaptador?.isEnabled == true),
                        "permisos" to tienePermisos(),
                        "conectado" to (socket?.isConnected == true),
                    )
                )
                "pedirPermisos" -> pedirPermisos(result)
                "activar" -> activar(result)
                "emparejados" -> emparejados(result)
                "conectar" -> conectar(call.argument<String>("direccion"), result)
                "desconectar" -> hilo.execute {
                    cerrarSocket()
                    principal.post { result.success(true) }
                }
                "imprimir" -> imprimir(call.argument<ByteArray>("datos"), result)
                else -> result.notImplemented()
            }
        }

        EventChannel(mensajero, canalBusqueda).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    iniciarBusqueda(events)
                }

                override fun onCancel(arguments: Any?) {
                    detenerBusqueda()
                }
            }
        )
    }

    // ---------------------------------------------------------------- Permisos

    private fun permisosNecesarios(): Array<String> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    private fun tienePermisos(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            permisosNecesarios().all {
                checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
            }

    private fun pedirPermisos(result: MethodChannel.Result) {
        if (tienePermisos()) {
            result.success(true)
            return
        }
        resultadoPermisos?.success(false)
        resultadoPermisos = result
        requestPermissions(permisosNecesarios(), codigoPermisos)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == codigoPermisos) {
            val concedidos = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            resultadoPermisos?.success(concedidos)
            resultadoPermisos = null
        }
    }

    @SuppressLint("MissingPermission")
    private fun activar(result: MethodChannel.Result) {
        val bt = adaptador
        if (bt == null) {
            result.success(false)
            return
        }
        if (bt.isEnabled) {
            result.success(true)
            return
        }
        try {
            resultadoActivar?.success(false)
            resultadoActivar = result
            @Suppress("DEPRECATION")
            startActivityForResult(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE), codigoActivar)
        } catch (e: SecurityException) {
            resultadoActivar = null
            result.error("SIN_PERMISO", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == codigoActivar) {
            resultadoActivar?.success(resultCode == RESULT_OK)
            resultadoActivar = null
        }
    }

    // ------------------------------------------------------------- Dispositivos

    @SuppressLint("MissingPermission")
    private fun mapaDispositivo(d: BluetoothDevice): Map<String, Any> = mapOf(
        "nombre" to (d.name ?: ""),
        "direccion" to d.address,
        "emparejado" to (d.bondState == BluetoothDevice.BOND_BONDED),
        "esImpresora" to (d.bluetoothClass?.majorDeviceClass == BluetoothClass.Device.Major.IMAGING),
    )

    @SuppressLint("MissingPermission")
    private fun emparejados(result: MethodChannel.Result) {
        val bt = adaptador
        if (bt == null) {
            result.success(emptyList<Map<String, Any>>())
            return
        }
        try {
            result.success(bt.bondedDevices.map { mapaDispositivo(it) })
        } catch (e: SecurityException) {
            result.error("SIN_PERMISO", e.message, null)
        }
    }

    @SuppressLint("MissingPermission")
    private fun iniciarBusqueda(events: EventChannel.EventSink) {
        val bt = adaptador
        if (bt == null || !tienePermisos()) {
            events.error("SIN_PERMISO", "Bluetooth no disponible o sin permisos", null)
            return
        }
        detenerBusqueda()
        val receptor = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                when (intent.action) {
                    BluetoothDevice.ACTION_FOUND -> {
                        val d: BluetoothDevice? =
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                intent.getParcelableExtra(
                                    BluetoothDevice.EXTRA_DEVICE,
                                    BluetoothDevice::class.java,
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                            }
                        if (d != null) events.success(mapaDispositivo(d))
                    }
                    BluetoothAdapter.ACTION_DISCOVERY_FINISHED ->
                        events.success(mapOf("fin" to true))
                }
            }
        }
        val filtro = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        // Solo recibe broadcasts del sistema, por lo que no requiere bandera
        // RECEIVER_EXPORTED / NOT_EXPORTED.
        registerReceiver(receptor, filtro)
        receptorBusqueda = receptor
        try {
            if (bt.isDiscovering) bt.cancelDiscovery()
            if (!bt.startDiscovery()) {
                events.error("BUSQUEDA", "No se pudo iniciar la búsqueda", null)
            }
        } catch (e: SecurityException) {
            events.error("SIN_PERMISO", e.message, null)
        }
    }

    @SuppressLint("MissingPermission")
    private fun detenerBusqueda() {
        receptorBusqueda?.let {
            try {
                unregisterReceiver(it)
            } catch (_: IllegalArgumentException) {
            }
        }
        receptorBusqueda = null
        try {
            adaptador?.cancelDiscovery()
        } catch (_: SecurityException) {
        }
    }

    // ------------------------------------------------------- Conexión e impresión

    @SuppressLint("MissingPermission")
    private fun conectar(direccion: String?, result: MethodChannel.Result) {
        val bt = adaptador
        if (bt == null || direccion == null) {
            result.error("CONEXION", "Dispositivo no válido", null)
            return
        }
        hilo.execute {
            try {
                cerrarSocket()
                bt.cancelDiscovery()
                val dispositivo = bt.getRemoteDevice(direccion)
                val s = try {
                    dispositivo.createRfcommSocketToServiceRecord(uuidSpp).also { it.connect() }
                } catch (e: IOException) {
                    // Algunas impresoras económicas solo aceptan conexión no segura.
                    dispositivo.createInsecureRfcommSocketToServiceRecord(uuidSpp)
                        .also { it.connect() }
                }
                socket = s
                principal.post { result.success(true) }
            } catch (e: Exception) {
                principal.post {
                    result.error("CONEXION", e.message ?: "No se pudo conectar", null)
                }
            }
        }
    }

    private fun imprimir(datos: ByteArray?, result: MethodChannel.Result) {
        if (datos == null) {
            result.error("IMPRESION", "Sin datos", null)
            return
        }
        hilo.execute {
            val s = socket
            if (s == null || !s.isConnected) {
                principal.post { result.error("IMPRESION", "Impresora no conectada", null) }
                return@execute
            }
            try {
                val salida = s.outputStream
                // Se envía en bloques pequeños para no saturar el búfer de la impresora.
                var i = 0
                while (i < datos.size) {
                    val fin = minOf(i + 256, datos.size)
                    salida.write(datos, i, fin - i)
                    salida.flush()
                    Thread.sleep(15)
                    i = fin
                }
                principal.post { result.success(true) }
            } catch (e: Exception) {
                cerrarSocket()
                principal.post {
                    result.error("IMPRESION", e.message ?: "Error al imprimir", null)
                }
            }
        }
    }

    private fun cerrarSocket() {
        try {
            socket?.close()
        } catch (_: IOException) {
        }
        socket = null
    }

    override fun onDestroy() {
        detenerBusqueda()
        hilo.execute { cerrarSocket() }
        hilo.shutdown()
        super.onDestroy()
    }
}
