package es.k4rnyx.totalteca

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Archivos en Android (canal «totalteca/archivos»), con el selector del sistema: sirve igual para la memoria del
 * aparato, la microSD y las nubes que tengan su app instalada (Google Drive, OneDrive, Dropbox, MEGA, Box…).
 *
 * - «elegir»: el archivo elegido se copia a trozos (el selector de file_selector lo cargaba entero en memoria y la
 *   P600 se cerraba con 50 MB) a files/abiertos/<n>/<nombre de verdad>, y junto a él, en «.uri», de dónde vino.
 * - «crear»: «Guardar como» en cualquier sitio: crea el documento y devuelve una ruta local igual que «elegir».
 * - «devolver»: escribe la copia local en su original (lo que dice «.uri»): así se guarda en la nube.
 * - «ver»: abre el original con la app que lo entienda (un informe con Word, Excel, el navegador…).
 *
 * Las copias van a files/ y no a cache/: Android puede vaciar la caché, y los catálogos abiertos se reabren de ahí.
 */
class MainActivity : FlutterActivity() {
    private val pedirArchivo = 4711
    private val pedirCrear = 4712
    private var pendiente: MethodChannel.Result? = null
    private var canalArchivos: MethodChannel? = null
    private val hiloPrincipal = Handler(Looper.getMainLooper())

    /** Avisa a la ventana de cuánto va la copia (bajar de Google Drive u otra nube puede tardar). */
    private fun avisarCopia(datos: Map<String, Any?>?) {
        hiloPrincipal.post { canalArchivos?.invokeMethod("copiando", datos) }
    }
    private val unidades by lazy { Unidades(this) }
    private val fotos by lazy { Fotos(this) }
    private val lectores by lazy { LectoresUsb(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "totalteca/unidades").setMethodCallHandler { llamada, resultado ->
            unidades.manejar(llamada, resultado)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "totalteca/lectores").setMethodCallHandler { llamada, resultado ->
            lectores.manejar(llamada, resultado)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "totalteca/fotos").setMethodCallHandler { llamada, resultado ->
            fotos.manejar(llamada, resultado)
        }
        canalArchivos = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "totalteca/archivos")
        canalArchivos?.setMethodCallHandler { llamada, resultado ->
            when (llamada.method) {
                "elegir" -> lanzar(resultado, pedirArchivo, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_ALLOW_MULTIPLE, llamada.argument<Boolean>("varios") == true)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                })
                "crear" -> lanzar(resultado, pedirCrear, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = llamada.argument<String>("tipo") ?: "application/octet-stream"
                    putExtra(Intent.EXTRA_TITLE, llamada.argument<String>("nombre") ?: "archivo")
                })
                "devolver" -> {
                    val ruta = llamada.argument<String>("ruta") ?: ""
                    enSegundoPlano(resultado) { devolver(File(ruta)) }
                }
                "ver" -> resultado.success(ver(File(llamada.argument<String>("ruta") ?: "")))
                "origen" -> resultado.success(origenDe(File(llamada.argument<String>("ruta") ?: "")))
                else -> resultado.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        unidades.aLaVista = true
    }

    override fun onPause() {
        super.onPause()
        unidades.aLaVista = false
    }

    private fun lanzar(resultado: MethodChannel.Result, codigo: Int, intento: Intent) {
        pendiente?.success(null)
        pendiente = resultado
        try {
            startActivityForResult(intento, codigo)
        } catch (e: Exception) {
            pendiente = null
            resultado.error("sin_selector", e.message, null)
        }
    }

    private fun enSegundoPlano(resultado: MethodChannel.Result, tarea: () -> Any?) {
        val principal = Handler(Looper.getMainLooper())
        Thread {
            try {
                val r = tarea()
                principal.post { resultado.success(r) }
            } catch (e: Exception) {
                principal.post { resultado.error("no_se_copia", e.message, null) }
            }
        }.start()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (unidades.alResultadoActividad(requestCode)) return
        if (fotos.alResultadoActividad(requestCode, resultCode, data)) return
        if (requestCode != pedirArchivo && requestCode != pedirCrear) return
        val resultado = pendiente ?: return
        pendiente = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            resultado.success(null)
            return
        }
        val uris = mutableListOf<Uri>()
        val varios = data.clipData
        if (varios != null) {
            for (i in 0 until varios.itemCount) uris.add(varios.getItemAt(i).uri)
        } else {
            data.data?.let { uris.add(it) }
        }
        for (u in uris) conservarPermiso(u, data.flags)
        val crear = requestCode == pedirCrear
        enSegundoPlano(resultado) {
            try {
                if (crear) {
                    uris.firstOrNull()?.let { copiaLocal(it, leer = false) }
                } else {
                    uris.mapIndexed { i, u -> copiaLocal(u, leer = true, indice = i, cuantos = uris.size) }
                }
            } finally {
                if (!crear) avisarCopia(null)
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (fotos.alResultadoPermisos(requestCode)) return
        unidades.alResultadoPermisos(requestCode)
    }

    /** Que el permiso dure aunque se cierre la app: así se puede guardar de vuelta otro día. */
    private fun conservarPermiso(uri: Uri, flags: Int) {
        val modo = flags and (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
        try {
            contentResolver.takePersistableUriPermission(uri, modo)
        } catch (_: Exception) {
            try {
                contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            } catch (_: Exception) {
            }
        }
    }

    /** Tamaño de [uri] en bytes (-1 si la app de la nube no lo dice). */
    private fun tamanoDe(uri: Uri): Long {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
                if (c.moveToFirst() && !c.isNull(0)) return c.getLong(0)
            }
        } catch (_: Exception) {
        }
        return -1
    }

    private fun nombreDe(uri: Uri): String {
        var nombre = "archivo"
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst() && !c.isNull(0)) nombre = c.getString(0)
            }
        } catch (_: Exception) {
        }
        return nombre.replace('/', '_')
    }

    /** Copia local de [uri] (en trozos de 1 MB; con [leer] = false, vacía), cada una en su carpeta para conservar el nombre. */
    private fun copiaLocal(uri: Uri, leer: Boolean, indice: Int = 0, cuantos: Int = 1): Map<String, String> {
        val nombre = nombreDe(uri)
        val carpeta = File(File(filesDir, "abiertos"), System.nanoTime().toString())
        carpeta.mkdirs()
        val destino = File(carpeta, nombre)
        if (leer) {
            contentResolver.openInputStream(uri).use { entrada ->
                if (entrada == null) throw IllegalStateException("No se puede leer $nombre")
                val total = tamanoDe(uri)
                fun aviso(hecho: Long) = avisarCopia(
                    mapOf("nombre" to nombre, "uri" to uri.toString(), "hecho" to hecho, "total" to total,
                        "indice" to indice, "cuantos" to cuantos))
                aviso(0)
                destino.outputStream().use { salida ->
                    val trozo = ByteArray(1 shl 20)
                    var hecho = 0L
                    var ultimo = 0L
                    while (true) {
                        val n = entrada.read(trozo)
                        if (n < 0) break
                        salida.write(trozo, 0, n)
                        hecho += n
                        val ahora = System.currentTimeMillis()
                        if (ahora - ultimo > 150) {
                            ultimo = ahora
                            aviso(hecho)
                        }
                    }
                    aviso(hecho)
                }
            }
        }
        File(carpeta, ".uri").writeText(uri.toString())
        return mapOf("ruta" to destino.path, "nombre" to nombre, "uri" to uri.toString())
    }

    private fun origenDe(local: File): String? {
        val f = File(local.parentFile, ".uri")
        return if (f.exists()) f.readText() else null
    }

    /** Abre el original de [local] con otra app. false = no tiene original o no hay app que lo abra. */
    private fun ver(local: File): Boolean {
        val uri = Uri.parse(origenDe(local) ?: return false)
        val intento = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, contentResolver.getType(uri) ?: "*/*")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return try {
            startActivity(Intent.createChooser(intento, null))
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Escribe [local] en su original. true = hecho; false = no tiene original. */
    private fun devolver(local: File): Boolean {
        val uri = Uri.parse(origenDe(local) ?: return false)
        // «wt» vacía el original antes de escribir; hay nubes que solo entienden «w» (y lo sustituyen entero).
        val salida = (try {
            contentResolver.openOutputStream(uri, "wt")
        } catch (_: Exception) {
            contentResolver.openOutputStream(uri, "w")
        }) ?: throw IllegalStateException("No se puede escribir")
        salida.use { s -> local.inputStream().use { it.copyTo(s, 1 shl 20) } }
        return true
    }
}
