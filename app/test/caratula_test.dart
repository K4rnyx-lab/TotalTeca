// «Guardar carátula…»: direcciones de Cover Art Archive por tamaño y paso a JPG o PNG (punto 24).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:totalteca/pantallas/caratula.dart';
import 'package:totalteca/util/formato.dart';

void main() {
  test('direcciones por tamaño', () {
    expect(direccionCaratula('abc', '500'), 'https://coverartarchive.org/release/abc/front-500');
    expect(direccionCaratula('abc', '1200'), 'https://coverartarchive.org/release/abc/front-1200');
    expect(direccionCaratula('abc', ''), 'https://coverartarchive.org/release/abc/front');
  });

  test('JPG a PNG y PNG a JPG; si ya está en el formato pedido, igual que viene', () {
    final imagen = img.Image(width: 40, height: 30)..clear(img.ColorRgb8(200, 30, 30));
    final jpg = img.encodeJpg(imagen);
    final png = img.encodePng(imagen);
    expect(identical(convertirCaratula(jpg, 'jpg'), jpg), isTrue);
    expect(identical(convertirCaratula(png, 'png'), png), isTrue);
    final aPng = convertirCaratula(jpg, 'png')!;
    expect(aPng.sublist(1, 4), 'PNG'.codeUnits);
    expect(img.decodePng(aPng)!.width, 40);
    final aJpg = convertirCaratula(png, 'jpg')!;
    expect(aJpg.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
    expect(img.decodeJpg(aJpg)!.height, 30);
    expect(convertirCaratula(Uint8List.fromList('no es una imagen'.codeUnits), 'png'), isNull);
  });

  test('nombre propuesto', () {
    expect(nombreCaratula('Artista', 'Mi canción', '2000', 'x'), 'Artista - Mi Canción - 2000');
    expect(
      mayusculaCadaPalabra('grandes éxitos (en directo) ¿por qué? AC/DC 2nd iPod'),
      'Grandes Éxitos (En Directo) ¿Por Qué? AC/DC 2nd IPod',
    );
    expect(nombreCaratula('Pink Floyd', 'The Wall', '', 'x'), 'Pink Floyd - The Wall');
    expect(nombreCaratula('', 'The Wall', '1979', 'x'), 'The Wall - 1979');
    expect(nombreCaratula('Pink Floyd', '', '1979', 'Disco 3'), 'Disco 3');
  });
}
