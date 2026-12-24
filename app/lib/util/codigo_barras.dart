// TotalTeca 2026 – leer el código de barras (EAN-13, EAN-8, UPC-A, UPC-E) de una foto de la parte trasera de un
// disco, para buscar su edición en MusicBrainz. Se lee dentro del programa (zxing_lib, Dart puro): sin internet ni
// servicios de Google, así que vale igual en Windows, en el móvil y en las tabletas con Android 5.
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing_lib/common.dart' show GlobalHistogramBinarizer, HybridBinarizer;
import 'package:zxing_lib/zxing.dart';

/// Los formatos de los discos (y libros, películas…): los demás (QR, Code 128…) no sirven para buscar la edición.
const _formatos = [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE];

/// Lee en segundo plano (puede tardar un par de segundos con una foto grande en una tableta antigua).
Future<String?> leerCodigoBarrasDeArchivo(Uint8List bytes) => Isolate.run(() => leerCodigoBarras(bytes));

/// El número del código de barras de la imagen [bytes] (JPG, PNG…), o null si no se encuentra ninguno.
/// Prueba la foto tal cual y girada un cuarto de vuelta, a dos tamaños y con dos formas de pasar a blanco y negro:
/// las fotos con el móvil salen torcidas, con sombras y a veces de lado.
String? leerCodigoBarras(Uint8List bytes) {
  img.Image? foto;
  try {
    foto = img.decodeImage(bytes);
  } catch (_) {
    return null;
  }
  if (foto == null) return null;
  foto = img.bakeOrientation(foto); // las fotos del móvil traen el giro aparte (EXIF)
  final lector = MultiFormatReader();
  const pistas = DecodeHint(possibleFormats: _formatos, tryHarder: true);
  final lado = math.max(foto.width, foto.height);
  for (final tope in [1600, 900, 2400]) {
    if (tope > lado && tope != 1600) continue;
    final escala = tope >= lado ? foto : img.copyResize(foto, width: foto.width * tope ~/ lado);
    for (final giro in [0, 90]) {
      final imagen = giro == 0 ? escala : img.copyRotate(escala, angle: giro);
      final fuente = RGBLuminanceSource.orig(imagen.width, imagen.height, _luminancia(imagen));
      for (final binarizar in [HybridBinarizer.new, GlobalHistogramBinarizer.new]) {
        try {
          final r = lector.decode(BinaryBitmap(binarizar(fuente)), pistas);
          final texto = r.text.trim();
          if (RegExp(r'^\d{6,14}$').hasMatch(texto)) return texto;
        } catch (_) {
          // NotFoundException, ChecksumException, FormatsException: se prueba la siguiente forma.
        }
      }
    }
  }
  return null;
}

Uint8List _luminancia(img.Image imagen) {
  final out = Uint8List(imagen.width * imagen.height);
  var k = 0;
  for (final p in imagen) {
    // Como zxing: (r + 2g + b) / 4.
    out[k++] = ((p.r.toInt() + 2 * p.g.toInt() + p.b.toInt()) >> 2) & 0xff;
  }
  return out;
}
