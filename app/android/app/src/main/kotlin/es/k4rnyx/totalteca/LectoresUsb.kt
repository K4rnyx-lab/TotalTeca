package es.k4rnyx.totalteca

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.SystemClock
import android.os.storage.StorageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Lectores de CD/DVD/Blu-ray por USB (canal «totalteca/lectores»). Android no los monta: TotalTeca les habla
 * directamente por USB. Aquí solo se buscan, se pide permiso y se abren; las órdenes al lector (protocolo Bulk-Only
 * y SCSI) y la lectura del disco las hace el núcleo con el descriptor de archivo de la conexión.
 *
 * Un pendrive también es «almacenamiento USB»: para no quitárselo a Android, solo se prueban los que tienen nombre de
 * lector (DVD, Blu-ray, CD…) o los que Android no ha montado al cabo de unos segundos.
 *
 * - «candidatos»: dispositivos de almacenamiento USB: id, nombre, si parece un lector por su nombre, si Android ha
 *   montado algo desde que se conectó y si ya se puede probar.
 * - «abrir» {id}: pide permiso (ventana del sistema) y abre la interfaz: {fd, entrada, salida, interfaz} o {error}.
 * - «cerrar» {id}: suelta la conexión.
 */
class LectoresUsb(private val actividad: Activity) {
    private val accionPermiso = "es.k4rnyx.totalteca.PERMISO_USB"
    private val usb = actividad.getSystemService(Context.USB_SERVICE) as UsbManager
    private val vistoDesde = HashMap<Int, Long>()
    private val montadosAlVer = HashMap<Int, Int>()
    private val inicio = SystemClock.elapsedRealtime()
    private val montajes = ArrayList<Long>()
    // Android 5 comprueba el pendrive (fsck) antes de montarlo, y con uno grande tarda más de 8 s: mientras dura,
    // no se prueba (P605 con la APK 29: pidió el permiso con un pendrive FAT32). «No se puede» (NOFS,
    // UNMOUNTABLE: NTFS en Android 5) = probar ya.
    private val comprobaciones = ArrayList<Long>()
    private val noMontables = ArrayList<Long>()
    private val abiertos = HashMap<Int, Pair<UsbDeviceConnection, UsbInterface>>()
    private var esperando: Pair<Int, MethodChannel.Result>? = null

    private val receptorMontaje = object : BroadcastReceiver() {
        override fun onReceive(c: Context?, i: Intent?) {
            synchronized(montajes) { montajes.add(SystemClock.elapsedRealtime()) }
        }
    }

    private val receptorEstado = object : BroadcastReceiver() {
        override fun onReceive(c: Context?, i: Intent?) {
            val ahora = SystemClock.elapsedRealtime()
            when (i?.action) {
                Intent.ACTION_MEDIA_CHECKING -> synchronized(montajes) { comprobaciones.add(ahora) }
                Intent.ACTION_MEDIA_NOFS, Intent.ACTION_MEDIA_UNMOUNTABLE -> synchronized(montajes) { noMontables.add(ahora) }
            }
        }
    }

    private val receptorPermiso = object : BroadcastReceiver() {
        override fun onReceive(c: Context?, i: Intent?) {
            val (id, resultado) = esperando ?: return
            esperando = null
            val dispositivo = usb.deviceList.values.firstOrNull { it.deviceId == id }
            if (dispositivo == null || !usb.hasPermission(dispositivo)) {
                resultado.success(mapOf("error" to "permiso"))
            } else {
                resultado.success(abrirYa(dispositivo))
            }
        }
    }

    init {
        try {
            actividad.registerReceiver(receptorMontaje, IntentFilter(Intent.ACTION_MEDIA_MOUNTED).apply { addDataScheme("file") })
        } catch (_: Exception) {
        }
        try {
            val f = IntentFilter().apply {
                addAction(Intent.ACTION_MEDIA_CHECKING)
                addAction(Intent.ACTION_MEDIA_NOFS)
                addAction(Intent.ACTION_MEDIA_UNMOUNTABLE)
                addDataScheme("file")
            }
            actividad.registerReceiver(receptorEstado, f)
        } catch (_: Exception) {
        }
        try {
            val filtro = IntentFilter(accionPermiso)
            if (Build.VERSION.SDK_INT >= 33) {
                actividad.registerReceiver(receptorPermiso, filtro, Context.RECEIVER_NOT_EXPORTED)
            } else {
                actividad.registerReceiver(receptorPermiso, filtro)
            }
        } catch (_: Exception) {
        }
    }

    fun manejar(llamada: MethodCall, resultado: MethodChannel.Result) {
        when (llamada.method) {
            "candidatos" -> resultado.success(candidatos())
            "abrir" -> abrir(llamada.argument<Int>("id") ?: -1, resultado)
            "cerrar" -> {
                cerrar(llamada.argument<Int>("id") ?: -1)
                resultado.success(true)
            }
            else -> resultado.notImplemented()
        }
    }

    private fun interfazAlmacenamiento(d: UsbDevice): UsbInterface? {
        for (i in 0 until d.interfaceCount) {
            val f = d.getInterface(i)
            // Clase 8 (almacenamiento), protocolo 0x50 (Bulk-Only); subclase 2 (ATAPI/MMC) o 6 (SCSI).
            if (f.interfaceClass == UsbConstants.USB_CLASS_MASS_STORAGE && f.interfaceProtocol == 0x50) return f
        }
        return null
    }

    private fun nombre(d: UsbDevice): String {
        val partes = ArrayList<String>()
        if (Build.VERSION.SDK_INT >= 21) {
            try {
                d.manufacturerName?.trim()?.takeIf { it.isNotEmpty() }?.let { partes.add(it) }
                d.productName?.trim()?.takeIf { it.isNotEmpty() }?.let { partes.add(it) }
            } catch (_: Exception) {
            }
        }
        return partes.joinToString(" ")
    }

    private val palabrasLector = Regex(
        "(dvd|cd-?r|cd-?rw|cdrom|cd-rom|blu-?ray|\\bbd[- ]?r|\\bbd[- ]?re\\b|bdxl|optical|odd\\b|super ?multi|" +
            "superdrive|slim ?portable|sdrw|gp[0-9]{2}|external drive|burner|writer)",
        RegexOption.IGNORE_CASE,
    )

    /// Hay montada alguna unidad USB (no la memoria del aparato ni una tarjeta SD).
    /// Particiones de almacenamiento USB (discos SCSI, número mayor 8) montadas ahora por vold.
    private fun usbMontados(): Int = try {
        Regex("/dev/block/vold/(public:)?8[:,]\\d+").findAll(java.io.File("/proc/mounts").readText()).count()
    } catch (_: Exception) {
        0
    }

    private fun hayUsbMontado(): Boolean {
        if (usbMontados() > 0) return true
        return try {
            val sm = actividad.getSystemService(Context.STORAGE_SERVICE) as StorageManager
            if (Build.VERSION.SDK_INT >= 24) {
                sm.storageVolumes.any { v ->
                    val desc = (v.getDescription(actividad) ?: "").lowercase()
                    v.isRemovable && !v.isPrimary && v.state == "mounted" && !desc.contains("sd")
                }
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun candidatos(): List<Map<String, Any?>> {
        val ahora = SystemClock.elapsedRealtime()
        val lista = ArrayList<Map<String, Any?>>()
        val presentes = HashSet<Int>()
        for (d in usb.deviceList.values) {
            interfazAlmacenamiento(d) ?: continue
            presentes.add(d.deviceId)
            val desde = vistoDesde.getOrPut(d.deviceId) { ahora }
            val montadosAntes = montadosAlVer.getOrPut(d.deviceId) { usbMontados() }
            val alEmpezar = desde - inicio < 4000
            val n = nombre(d)
            val porNombre = palabrasLector.containsMatchIn(n)
            // Android lo ha montado: aviso de montaje desde que se conectó, más particiones USB montadas que
            // cuando apareció, o (si ya estaba al abrir TotalTeca) alguna unidad USB montada.
            val montado = synchronized(montajes) { montajes.any { it >= desde - 10000 } } ||
                usbMontados() > montadosAntes || (alEmpezar && hayUsbMontado())
            val (comprobando, noMontable) = synchronized(montajes) {
                val ultimaComprobacion = comprobaciones.filter { it >= desde - 10000 }.maxOrNull()
                Pair(
                    ultimaComprobacion != null && montajes.none { it >= ultimaComprobacion },
                    noMontables.any { it >= desde - 10000 },
                )
            }
            lista.add(
                mapOf(
                    "id" to d.deviceId,
                    "nombre" to n,
                    "porNombre" to porNombre,
                    "montado" to montado,
                    "probar" to (porNombre || (!montado && (noMontable || (!comprobando && ahora - desde >= 15000) ||
                        ahora - desde >= 90000))),
                    "abierto" to abiertos.containsKey(d.deviceId),
                ),
            )
        }
        // Lo que ya no está: se suelta.
        for (id in abiertos.keys.toList()) if (id !in presentes) cerrar(id)
        vistoDesde.keys.retainAll(presentes)
        montadosAlVer.keys.retainAll(presentes)
        return lista
    }

    private fun abrir(id: Int, resultado: MethodChannel.Result) {
        val d = usb.deviceList.values.firstOrNull { it.deviceId == id }
        if (d == null) {
            resultado.success(mapOf("error" to "no está"))
            return
        }
        if (usb.hasPermission(d)) {
            resultado.success(abrirYa(d))
            return
        }
        if (esperando != null) {
            resultado.success(mapOf("error" to "ocupado"))
            return
        }
        esperando = Pair(id, resultado)
        val intento = Intent(accionPermiso).setPackage(actividad.packageName)
        val flags = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
        try {
            usb.requestPermission(d, PendingIntent.getBroadcast(actividad, 0, intento, flags))
        } catch (e: Exception) {
            esperando = null
            resultado.success(mapOf("error" to (e.message ?: "permiso")))
        }
    }

    private fun abrirYa(d: UsbDevice): Map<String, Any?> {
        abiertos[d.deviceId]?.let { (c, f) ->
            return datos(c, f) ?: mapOf("error" to "extremos")
        }
        val f = interfazAlmacenamiento(d) ?: return mapOf("error" to "interfaz")
        val c = usb.openDevice(d) ?: return mapOf("error" to "abrir")
        if (!c.claimInterface(f, true)) {
            c.close()
            return mapOf("error" to "reclamar")
        }
        val r = datos(c, f)
        if (r == null) {
            c.releaseInterface(f)
            c.close()
            return mapOf("error" to "extremos")
        }
        abiertos[d.deviceId] = Pair(c, f)
        return r
    }

    private fun datos(c: UsbDeviceConnection, f: UsbInterface): Map<String, Any?>? {
        var entrada = -1
        var salida = -1
        for (i in 0 until f.endpointCount) {
            val e = f.getEndpoint(i)
            if (e.type != UsbConstants.USB_ENDPOINT_XFER_BULK) continue
            if (e.direction == UsbConstants.USB_DIR_IN) entrada = e.address else salida = e.address
        }
        if (entrada < 0 || salida < 0) return null
        return mapOf("fd" to c.fileDescriptor, "entrada" to entrada, "salida" to salida, "interfaz" to f.id)
    }

    private fun cerrar(id: Int) {
        abiertos.remove(id)?.let { (c, f) ->
            try {
                c.releaseInterface(f)
            } catch (_: Exception) {
            }
            c.close()
        }
    }
}
