package es.k4rnyx.totalteca

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Fotos de discos (canal «totalteca/fotos»), para reconocer el disco: código de barras, texto de la parte trasera y
 * portada.
 *
 * - «camara»: abre la cámara del aparato (la app de cámara que haya) y devuelve la ruta de la foto. Antes pide el
 *   permiso de la cámara como las demás apps (desde Android 6; en Android 11 y posteriores con «Mientras se usa la
 *   app», «Solo esta vez» y «No permitir»). Si se niega, da el error «sin_permiso» con «siempre» cuando Android ya no
 *   lo vuelve a preguntar (entonces solo se puede dar en los ajustes de la app: «ajustesApp»).
 * - «camaraCompleta»: abre la app de cámara normal, con todos sus modos (macro, zoom, enfoque…), que la cámara
 *   abierta para una sola foto no ofrece (pedido por el usuario el 24/12/2026). Esa cámara no devuelve la foto: al
 *   volver a TotalTeca se abre la galería (las fotos más recientes primero) para tocar la que se acaba de hacer. No
 *   necesita el permiso de la cámara (la foto la hace la otra app y se guarda en su galería).
 * - «galeria»: elige una o varias imágenes (galería, Mis archivos, Drive…) y devuelve sus rutas.
 * - «texto»: lee el texto de una foto con ML Kit (el modelo va dentro de la APK: sin conexión, sin la tienda de
 *   Google, desde Android 5) y devuelve cada línea con su recuadro, para saber qué letras son grandes.
 * - «limpiar»: borra las fotos copiadas.
 *
 * Las fotos se guardan reducidas (2000 px como mucho y ya derechas): una de 12 Mpx ocupa 48 MB en memoria y la
 * Galaxy Note 10.1 2014 se queda corta; a 2000 px se leen igual el código de barras y el texto.
 */
class Fotos(private val actividad: Activity) {
    private val pedirCamara = 4731
    private val pedirGaleria = 4732
    private val pedirPermisoCamara = 4733
    private val pedirCamaraCompleta = 4734
    private val pedirGaleriaReciente = 4735
    private var esperaPermiso: MethodChannel.Result? = null
    private var pendiente: MethodChannel.Result? = null
    private var fotoCamara: File? = null
    private val principal = Handler(Looper.getMainLooper())

    private val carpeta: File
        get() = File(actividad.cacheDir, "fotos").apply { mkdirs() }

    fun manejar(llamada: MethodCall, resultado: MethodChannel.Result) {
        when (llamada.method) {
            "hayCamara" -> resultado.success(
                actividad.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY) &&
                    Intent(MediaStore.ACTION_IMAGE_CAPTURE).resolveActivity(actividad.packageManager) != null
            )
            "camara" -> conPermisoCamara(resultado)
            "hayCamaraCompleta" -> resultado.success(
                actividad.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY) &&
                    Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA).resolveActivity(actividad.packageManager) != null
            )
            "camaraCompleta" -> {
                lanzar(resultado, pedirCamaraCompleta, Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA))
                // Un aviso que se ve encima de la cámara: cómo volver.
                llamada.argument<String>("aviso")?.let {
                    if (it.isNotEmpty()) android.widget.Toast.makeText(actividad, it, android.widget.Toast.LENGTH_LONG).show()
                }
            }
            "ajustesApp" -> resultado.success(try {
                actividad.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${actividad.packageName}"))
                )
                true
            } catch (_: Exception) {
                false
            })
            "galeria" -> lanzar(resultado, pedirGaleria, Intent(Intent.ACTION_GET_CONTENT).apply {
                type = "image/*"
                addCategory(Intent.CATEGORY_OPENABLE)
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            })
            "texto" -> texto(llamada.argument<String>("ruta") ?: "", resultado)
            "limpiar" -> {
                carpeta.listFiles()?.forEach { it.delete() }
                resultado.success(true)
            }
            else -> resultado.notImplemented()
        }
    }

    private fun hayPermisoCamara() =
        Build.VERSION.SDK_INT < 23 ||
            actividad.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

    /** Si Android daba explicación antes de preguntar (ya se había dicho «No permitir» una vez). */
    private var explicacionAntes = false

    /** Apuntado cuando Android ya no vuelve a preguntar (se borra al tener el permiso). */
    private val ajustes get() = actividad.getSharedPreferences("totalteca_fotos", Activity.MODE_PRIVATE)

    private fun conPermisoCamara(resultado: MethodChannel.Result) {
        if (hayPermisoCamara()) {
            ajustes.edit().remove("camara_nunca").apply()
            return camara(resultado)
        }
        esperaPermiso?.success(null)
        esperaPermiso = resultado
        explicacionAntes = Build.VERSION.SDK_INT >= 23 &&
            actividad.shouldShowRequestPermissionRationale(Manifest.permission.CAMERA)
        actividad.requestPermissions(arrayOf(Manifest.permission.CAMERA), pedirPermisoCamara)
    }

    /** true = era suyo. */
    fun alResultadoPermisos(codigo: Int): Boolean {
        if (codigo != pedirPermisoCamara) return false
        val resultado = esperaPermiso ?: return true
        esperaPermiso = null
        if (hayPermisoCamara()) {
            ajustes.edit().remove("camara_nunca").apply()
            camara(resultado)
        } else {
            // Android ya no lo preguntará más si antes daba explicación y ahora no (segundo «No permitir» o «No volver
            // a preguntar»), o si ya se había visto así. Cerrar la pregunta con Atrás sin elegir nada también deja sin
            // explicación, pero Android vuelve a preguntar: eso no es «siempre» (A55 con la APK 17, 24/12/2026).
            val explicacion = Build.VERSION.SDK_INT >= 23 &&
                actividad.shouldShowRequestPermissionRationale(Manifest.permission.CAMERA)
            val siempre = Build.VERSION.SDK_INT >= 23 && !explicacion &&
                (explicacionAntes || ajustes.getBoolean("camara_nunca", false))
            if (siempre) ajustes.edit().putBoolean("camara_nunca", true).apply()
            resultado.error("sin_permiso", if (siempre) "siempre" else "", null)
        }
        return true
    }

    private fun camara(resultado: MethodChannel.Result) {
        val f = File(carpeta, "camara-${System.nanoTime()}.jpg")
        fotoCamara = f
        val uri = FileProvider.getUriForFile(actividad, "${actividad.packageName}.fotos", f)
        val intento = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
            putExtra(MediaStore.EXTRA_OUTPUT, uri)
            // Android 5 necesita el permiso en el ClipData (y, por si acaso, dado a cada app de cámara).
            clipData = ClipData.newRawUri("", uri)
            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        for (r in actividad.packageManager.queryIntentActivities(intento, PackageManager.MATCH_DEFAULT_ONLY)) {
            actividad.grantUriPermission(
                r.activityInfo.packageName, uri,
                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
        }
        lanzar(resultado, pedirCamara, intento)
    }

    private fun lanzar(resultado: MethodChannel.Result, codigo: Int, intento: Intent) {
        pendiente?.success(null)
        pendiente = resultado
        try {
            actividad.startActivityForResult(intento, codigo)
        } catch (e: Exception) {
            pendiente = null
            resultado.error("sin_app", e.message, null)
        }
    }

    /** true = era suyo (lo ha atendido). */
    fun alResultadoActividad(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != pedirCamara && requestCode != pedirGaleria && requestCode != pedirCamaraCompleta &&
            requestCode != pedirGaleriaReciente
        ) return false
        val resultado = pendiente ?: return true
        pendiente = null
        if (requestCode == pedirCamaraCompleta) {
            // La cámara normal acaba siempre «cancelada» (no devuelve nada): ahora la galería, para elegir la foto.
            principal.postDelayed({ galeriaReciente(resultado) }, 300)
            return true
        }
        if (resultCode != Activity.RESULT_OK) {
            resultado.success(null)
            return true
        }
        if (requestCode == pedirCamara) {
            val f = fotoCamara
            enSegundoPlano(resultado) {
                if (f == null || !f.exists() || f.length() == 0L) null
                else listOf(reducir(f.inputStream().use { BitmapFactory.decodeStream(it, null, opciones(f)) }, f, f))
            }
            return true
        }
        val uris = mutableListOf<Uri>()
        val varios = data?.clipData
        if (varios != null) for (i in 0 until varios.itemCount) uris.add(varios.getItemAt(i).uri)
        else data?.data?.let { uris.add(it) }
        enSegundoPlano(resultado) {
            uris.mapNotNull { u ->
                // Copia y luego se reduce: así se puede leer su giro (EXIF) con una ruta, también en Android 5.
                val copia = File(carpeta, "elegida-${System.nanoTime()}")
                actividad.contentResolver.openInputStream(u)?.use { e -> copia.outputStream().use { e.copyTo(it) } }
                    ?: return@mapNotNull null
                val destino = File(carpeta, "foto-${System.nanoTime()}.jpg")
                val b = BitmapFactory.decodeFile(copia.path, opciones(copia))
                val r = if (b == null) null else reducir(b, copia, destino)
                copia.delete()
                r
            }
        }
        return true
    }

    /** La galería del aparato (fotos más recientes primero); si no hay, el selector de imágenes. */
    private fun galeriaReciente(resultado: MethodChannel.Result) {
        val galeria = Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI).apply { type = "image/*" }
        if (galeria.resolveActivity(actividad.packageManager) != null) {
            lanzar(resultado, pedirGaleriaReciente, galeria)
        } else {
            lanzar(resultado, pedirGaleria, Intent(Intent.ACTION_GET_CONTENT).apply {
                type = "image/*"
                addCategory(Intent.CATEGORY_OPENABLE)
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            })
        }
    }

    /** Opciones para leerla ya a menos de 4000 px (luego se ajusta a 2000). */
    private fun opciones(f: File): BitmapFactory.Options {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(f.path, o)
        var escala = 1
        while (maxOf(o.outWidth, o.outHeight) / (escala * 2) >= 2000) escala *= 2
        return BitmapFactory.Options().apply { inSampleSize = escala }
    }

    /** La foto [b] (leída de [origen]) derecha y a 2000 px como mucho, en JPG en [destino]. Devuelve su ruta. */
    private fun reducir(b: Bitmap?, origen: File, destino: File): String? {
        if (b == null) return null
        var bmp: Bitmap = b
        val giro = try {
            when (ExifInterface(origen.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        } catch (_: Exception) {
            0f
        }
        val lado = maxOf(bmp.width, bmp.height)
        val escala = if (lado > 2000) 2000f / lado else 1f
        if (giro != 0f || escala != 1f) {
            val m = Matrix().apply {
                postScale(escala, escala)
                postRotate(giro)
            }
            val nueva = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
            if (nueva !== bmp) bmp.recycle()
            bmp = nueva
        }
        destino.outputStream().use { bmp.compress(Bitmap.CompressFormat.JPEG, 92, it) }
        bmp.recycle()
        return destino.path
    }

    private fun texto(ruta: String, resultado: MethodChannel.Result) {
        try {
            val b = BitmapFactory.decodeFile(ruta) ?: return resultado.success(emptyList<Any>())
            val lector = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            lector.process(InputImage.fromBitmap(b, 0))
                .addOnSuccessListener { t ->
                    val lineas = mutableListOf<Map<String, Any>>()
                    for (bloque in t.textBlocks) {
                        for (l in bloque.lines) {
                            val r = l.boundingBox ?: continue
                            lineas.add(mapOf("texto" to l.text, "x" to r.left, "y" to r.top, "ancho" to r.width(),
                                "alto" to r.height(), "bloque" to t.textBlocks.indexOf(bloque)))
                        }
                    }
                    resultado.success(mapOf("lineas" to lineas, "ancho" to b.width, "alto" to b.height))
                    lector.close()
                }
                .addOnFailureListener { e ->
                    resultado.error("sin_texto", e.message, null)
                    lector.close()
                }
        } catch (e: Throwable) {
            resultado.error("sin_texto", e.message, null)
        }
    }

    private fun enSegundoPlano(resultado: MethodChannel.Result, tarea: () -> Any?) {
        Thread {
            try {
                val r = tarea()
                principal.post { resultado.success(r) }
            } catch (e: Throwable) {
                principal.post { resultado.error("sin_foto", e.message, null) }
            }
        }.start()
    }
}
