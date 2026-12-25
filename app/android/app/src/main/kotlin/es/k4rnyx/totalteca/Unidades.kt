package es.k4rnyx.totalteca

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.StatFs
import android.os.storage.StorageManager
import android.provider.Settings
import android.view.KeyCharacterMap
import android.view.KeyEvent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Unidades en Android (canal «totalteca/unidades»): pendrives por OTG, tarjetas microSD, discos USB y la memoria
 * del aparato. Con el permiso de leer el almacenamiento (en Android 11 o posterior, «Acceso a todos los archivos»)
 * se leen con rutas normales (/storage/XXXX-XXXX), así que sirve el mismo lector del núcleo que en Windows.
 *
 * - «volumenes»: las unidades montadas: ruta, nombre, uuid (el número de serie del sistema de archivos), si es
 *   extraíble y si es la memoria del aparato.
 * - «permiso» / «pedirPermiso»: si se pueden leer; pedirlo (ventana del sistema o, en Android 11+, sus ajustes).
 * - «ajustes»: abre los ajustes de almacenamiento (una app no puede expulsar una unidad: se hace allí).
 * - «volverAlConectar»: hasta Android 9, al montarse una unidad con TotalTeca abierta, vuelve al frente (las
 *   tabletas Samsung con Android 5 abren su explorador de archivos solas y tapaban TotalTeca). Desde Android 10 una
 *   app no puede ponerse delante sola: devuelve false y no hace nada.
 */
class Unidades(private val actividad: Activity) {
    private val codigoPermiso = 4721
    private val codigoTodos = 4722
    private var pendiente: MethodChannel.Result? = null

    fun manejar(llamada: MethodCall, resultado: MethodChannel.Result) {
        when (llamada.method) {
            "volumenes" -> resultado.success(volumenes())
            "permiso" -> resultado.success(hayPermiso())
            "pedirPermiso" -> pedir(resultado)
            "ajustes" -> resultado.success(abrirAjustes())
            "expulsar" -> resultado.success(expulsar())
            "barraNavegacion" -> resultado.success(hayBarraNavegacion())
            "volverAlConectar" -> resultado.success(volverAlConectar(llamada.argument<Boolean>("activo") == true))
            else -> resultado.notImplemented()
        }
    }

    /// Si el aparato dibuja la barra de navegación en la pantalla (▢ ○ ‹). Las tabletas con botones físicos debajo
    /// de la pantalla (Galaxy Note 10.1 2014) no la tienen: ninguna app puede mostrarla.
    private fun hayBarraNavegacion(): Boolean {
        if (KeyCharacterMap.deviceHasKey(KeyEvent.KEYCODE_BACK) && KeyCharacterMap.deviceHasKey(KeyEvent.KEYCODE_HOME)) {
            return false
        }
        val id = actividad.resources.getIdentifier("config_showNavigationBar", "bool", "android")
        return if (id > 0) actividad.resources.getBoolean(id) else true
    }

    /// Si TotalTeca está a la vista (lo dice MainActivity en onResume/onPause) y cuándo dejó de estarlo.
    var aLaVista = true
        set(v) {
            if (field && !v) dejoDeVerseEn = SystemClock.elapsedRealtime()
            field = v
        }
    private var dejoDeVerseEn = 0L
    private var receptor: BroadcastReceiver? = null
    private val principal = Handler(Looper.getMainLooper())

    private fun volverAlConectar(activo: Boolean): Boolean {
        if (Build.VERSION.SDK_INT >= 29) return false
        receptor?.let {
            try {
                actividad.unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        receptor = null
        if (!activo) return true
        val r = object : BroadcastReceiver() {
            override fun onReceive(c: Context?, i: Intent?) {
                // Solo si TotalTeca estaba delante al conectar (o el explorador acaba de taparla): si estaba en segundo
                // plano, se queda allí (P605 con la APK 25).
                val reciente = SystemClock.elapsedRealtime() - dejoDeVerseEn < 2500
                if (!aLaVista && !reciente) return
                // El explorador del sistema se abre un momento después de montar la unidad: se mira varias veces.
                for (espera in longArrayOf(1200, 2500, 4000, 6000)) {
                    principal.postDelayed({ alFrente() }, espera)
                }
            }
        }
        actividad.registerReceiver(r, IntentFilter(Intent.ACTION_MEDIA_MOUNTED).apply { addDataScheme("file") })
        receptor = r
        return true
    }

    private fun alFrente() {
        if (aLaVista || actividad.isFinishing) return
        try {
            val am = actividad.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.moveTaskToFront(actividad.taskId, 0)
        } catch (_: Exception) {
        }
    }

    /// Ninguna app puede expulsar una unidad: se lleva a la persona a donde puede hacerlo. Hasta Android 10 los
    /// ajustes de Almacenamiento listan la unidad USB (tabletas del usuario); en los recientes no (Galaxy A55), pero
    /// la notificación «Almacenamiento USB añadido» lleva «Expulsar»: se abre la persiana de notificaciones.
    private fun expulsar(): String {
        if (Build.VERSION.SDK_INT < 30) return if (abrirAjustes()) "ajustes" else "nada"
        return try {
            @Suppress("WrongConstant")
            val barra = actividad.getSystemService("statusbar")
            barra!!.javaClass.getMethod("expandNotificationsPanel").invoke(barra)
            "notificaciones"
        } catch (_: Throwable) {
            "nada"
        }
    }

    private fun hayPermiso(): Boolean = when {
        Build.VERSION.SDK_INT >= 30 -> Environment.isExternalStorageManager()
        Build.VERSION.SDK_INT >= 23 ->
            actividad.checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
        else -> true // Android 5: se concede al instalar
    }

    private fun pedir(resultado: MethodChannel.Result) {
        if (hayPermiso()) {
            resultado.success(true)
            return
        }
        pendiente?.success(false)
        pendiente = resultado
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                try {
                    actividad.startActivityForResult(
                        Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:" + actividad.packageName)),
                        codigoTodos,
                    )
                } catch (_: Exception) {
                    actividad.startActivityForResult(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION), codigoTodos)
                }
            } else if (Build.VERSION.SDK_INT >= 23) {
                actividad.requestPermissions(
                    arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE, Manifest.permission.WRITE_EXTERNAL_STORAGE),
                    codigoPermiso,
                )
            }
        } catch (e: Exception) {
            pendiente = null
            resultado.success(false)
        }
    }

    /** Vuelta de los ajustes de «Acceso a todos los archivos». true = era suyo. */
    fun alResultadoActividad(codigo: Int): Boolean {
        if (codigo != codigoTodos) return false
        pendiente?.success(hayPermiso())
        pendiente = null
        return true
    }

    /** Respuesta de la ventana de permisos. true = era suyo. */
    fun alResultadoPermisos(codigo: Int): Boolean {
        if (codigo != codigoPermiso) return false
        pendiente?.success(hayPermiso())
        pendiente = null
        return true
    }

    private fun abrirAjustes(): Boolean {
        for (accion in listOf(Settings.ACTION_INTERNAL_STORAGE_SETTINGS, Settings.ACTION_MEMORY_CARD_SETTINGS, Settings.ACTION_SETTINGS)) {
            try {
                actividad.startActivity(Intent(accion))
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }

    private fun volumenes(): List<Map<String, Any?>> {
        val sm = actividad.getSystemService(Context.STORAGE_SERVICE) as StorageManager
        val out = mutableListOf<Map<String, Any?>>()
        val vistas = mutableSetOf<String>()
        val lista: List<Any> = try {
            if (Build.VERSION.SDK_INT >= 24) sm.storageVolumes.toList()
            else (sm.javaClass.getMethod("getVolumeList").invoke(sm) as Array<*>).filterNotNull()
        } catch (_: Exception) {
            emptyList()
        }
        // Rutas que Android da a cada unidad montada (…/Android/data/<app>/files): sirven cuando la del volumen no se
        // puede pedir (en Android 7-10 es interna).
        val montadas = try {
            actividad.getExternalFilesDirs(null).filterNotNull().mapNotNull { f ->
                val r = f.path
                val i = r.indexOf("/Android/data/")
                if (i > 0) r.substring(0, i) else null
            }
        } catch (_: Exception) {
            emptyList()
        }
        for (v in lista) {
            val uuid = llamar(v, "getUuid") as? String
            val primaria = llamar(v, "isPrimary") as? Boolean ?: false
            val extraible = llamar(v, "isRemovable") as? Boolean ?: !primaria
            var ruta: String? = null
            if (Build.VERSION.SDK_INT >= 30) ruta = (llamar(v, "getDirectory") as? File)?.path
            if (ruta == null) ruta = llamar(v, "getPath") as? String
            if (ruta == null && primaria) ruta = Environment.getExternalStorageDirectory().path
            if (ruta == null && uuid != null) ruta = montadas.firstOrNull { it.endsWith("/$uuid") } ?: "/storage/$uuid"
            if (ruta == null || !vistas.add(ruta)) continue
            val estado = (llamar(v, "getState") as? String) ?: estadoPorReflexion(sm, ruta)
            if (estado != null && estado != Environment.MEDIA_MOUNTED && estado != Environment.MEDIA_MOUNTED_READ_ONLY) continue
            if (estado == null && !File(ruta).exists()) continue
            val nombre = try {
                v.javaClass.getMethod("getDescription", Context::class.java).invoke(v, actividad) as? String
            } catch (_: Exception) {
                null
            } ?: (llamar(v, "getUserLabel") as? String) ?: File(ruta).name
            var capacidad = 0L
            var libre = 0L
            try {
                val s = StatFs(ruta)
                capacidad = s.blockCountLong * s.blockSizeLong
                libre = s.availableBlocksLong * s.blockSizeLong
            } catch (_: Exception) {
            }
            out.add(
                mapOf(
                    "ruta" to ruta, "nombre" to nombre, "uuid" to uuid, "extraible" to extraible,
                    "principal" to primaria, "capacidad" to capacidad, "libre" to libre,
                ),
            )
        }
        return out
    }

    private fun estadoPorReflexion(sm: StorageManager, ruta: String): String? = try {
        sm.javaClass.getMethod("getVolumeState", String::class.java).invoke(sm, ruta) as? String
    } catch (_: Exception) {
        null
    }

    private fun llamar(o: Any, metodo: String): Any? = try {
        o.javaClass.getMethod(metodo).invoke(o)
    } catch (_: Throwable) {
        null
    }
}
