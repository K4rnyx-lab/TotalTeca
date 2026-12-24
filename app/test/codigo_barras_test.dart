// Leer el código de barras de una foto (util/codigo_barras.dart): un EAN-13 dibujado y estropeado como una foto
// hecha con el móvil (torcido, de lado, borroso, con ruido, pequeño dentro de la foto y en JPG malo).
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:totalteca/util/codigo_barras.dart';
import 'package:zxing_lib/oned.dart' show EAN13Writer, UPCAWriter;
import 'package:zxing_lib/zxing.dart' show BarcodeFormat;

img.Image _dibujar(String codigo, {bool upc = false}) {
  final m = upc
      ? UPCAWriter().encode(codigo, BarcodeFormat.upcA, 400, 160)
      : EAN13Writer().encode(codigo, BarcodeFormat.ean13, 400, 160);
  final im = img.Image(width: m.width + 60, height: m.height + 60);
  img.fill(im, color: img.ColorRgb8(250, 248, 240));
  for (var y = 0; y < m.height; y++) {
    for (var x = 0; x < m.width; x++) {
      if (m.get(x, y)) im.setPixelRgb(x + 30, y + 30, 20, 20, 25);
    }
  }
  return im;
}

/// Como una foto: el código pequeño en una «contraportada» grande, girado, borroso, con ruido y en JPG.
Uint8List _comoFoto(img.Image codigo, {double angulo = 0, int cuartos = 0, int calidad = 60}) {
  final r = math.Random(7);
  final foto = img.Image(width: 1800, height: 1400);
  img.fill(foto, color: img.ColorRgb8(90, 60, 120));
  img.fillRect(foto, x1: 200, y1: 150, x2: 1600, y2: 1250, color: img.ColorRgb8(235, 230, 220));
  var c = img.copyRotate(codigo, angle: angulo, interpolation: img.Interpolation.linear);
  img.compositeImage(foto, c, dstX: 900, dstY: 800);
  var f = img.gaussianBlur(foto, radius: 2);
  for (final p in f) {
    final n = r.nextInt(31) - 15;
    p
      ..r = (p.r + n).clamp(0, 255)
      ..g = (p.g + n).clamp(0, 255)
      ..b = (p.b + n).clamp(0, 255);
  }
  if (cuartos != 0) f = img.copyRotate(f, angle: 90 * cuartos);
  return img.encodeJpg(f, quality: calidad);
}

void main() {
  test('lee un EAN-13 limpio', () {
    expect(leerCodigoBarras(img.encodePng(_dibujar('4006381333931'))), '4006381333931');
  });

  test('lee un EAN-13 en una foto torcida, borrosa, con ruido y en JPG', () {
    expect(leerCodigoBarras(_comoFoto(_dibujar('5099750442227'), angulo: 6)), '5099750442227');
  });

  test('lee la foto hecha de lado (un cuarto de vuelta)', () {
    // Con un 0 delante, zxing lo da como UPC-A (12 cifras): es el mismo código (la búsqueda prueba las dos formas).
    expect(leerCodigoBarras(_comoFoto(_dibujar('0724384960650'), cuartos: 1)), anyOf('0724384960650', '724384960650'));
  });

  test('lee un UPC-A (discos de Estados Unidos)', () {
    expect(leerCodigoBarras(_comoFoto(_dibujar('075678164125', upc: true))), anyOf('075678164125', '0075678164125'));
  });

  test('sin código de barras o con algo que no es una imagen, null', () {
    final vacia = img.Image(width: 600, height: 400);
    img.fill(vacia, color: img.ColorRgb8(200, 200, 200));
    expect(leerCodigoBarras(img.encodeJpg(vacia)), isNull);
    expect(leerCodigoBarras(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });
}
