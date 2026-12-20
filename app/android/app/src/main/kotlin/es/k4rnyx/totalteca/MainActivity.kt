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
 * Selector de archivos propio (20/12/2026): el de file_selector carga el archivo entero en memoria y la P600
 * (Android 5, 32 bits) se cerraba con un catálogo de 50 MB. Aquí el archivo elegido se copia a trozos a la caché
 * de la app, con su nombre de verdad (el otro lo llamaba «….bin»), y se devuelve la ruta de esa copia.
 */
class MainActivity : FlutterActivity() {
    private val pedirArchivo = 4711
    private var pendiente: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "totalteca/archivos").setMethodCallHandler { llamada, resultado ->
            when (llamada.method) {
                "elegir" -> {
                    pendiente?.success(null)
                    pendiente = resultado
                    val intento = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, llamada.argument<Boolean>("varios") == true)
                    }
                    try {
                        startActivityForResult(intento, pedirArchivo)
                    } catch (e: Exception) {
                        pendiente = null
                        resultado.error("sin_selector", e.message, null)
                    }
                }
                else -> resultado.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pedirArchivo) return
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
        val principal = Handler(Looper.getMainLooper())
        Thread {
            try {
                val lista = uris.map { copiar(it) }
                principal.post { resultado.success(lista) }
            } catch (e: Exception) {
                principal.post { resultado.error("no_se_copia", e.message, null) }
            }
        }.start()
    }

    /** Copia el documento a la caché en trozos de 1 MB; cada uno en su carpeta para conservar el nombre. */
    private fun copiar(uri: Uri): Map<String, String> {
        var nombre = "archivo"
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) nombre = c.getString(0)
        }
        nombre = nombre.replace('/', '_')
        val carpeta = File(File(cacheDir, "abiertos"), System.nanoTime().toString())
        carpeta.mkdirs()
        val destino = File(carpeta, nombre)
        contentResolver.openInputStream(uri).use { entrada ->
            if (entrada == null) throw IllegalStateException("No se puede leer $nombre")
            destino.outputStream().use { salida -> entrada.copyTo(salida, 1 shl 20) }
        }
        return mapOf("ruta" to destino.path, "nombre" to nombre, "uri" to uri.toString())
    }
}
