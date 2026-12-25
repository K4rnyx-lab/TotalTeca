// ROM en .zip o .7z: «Buscar el juego…» en las carpetas con nombre de consola y huellas del índice del .7z.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/juego.dart';

void main() {
  late Directory datos, trabajo;
  setUp(() {
    datos = Directory.systemTemp.createTempSync('tt_roms_');
    trabajo = Directory.systemTemp.createTempSync('tt_cat_');
    final snes = Directory(p.join(datos.path, 'Roms', 'SNES'))..createSync(recursive: true);
    File(p.join(snes.path, 'Juego (Europe).7z')).writeAsBytesSync(List.filled(10, 1));
    final mame = Directory(p.join(datos.path, 'Roms', 'MAME'))..createSync(recursive: true);
    File(p.join(mame.path, 'mslug.zip')).writeAsBytesSync(List.filled(10, 2));
    final otros = Directory(p.join(datos.path, 'Copias'))..createSync();
    File(p.join(otros.path, 'fotos.7z')).writeAsBytesSync(List.filled(10, 3));
  });
  tearDown(() {
    datos.deleteSync(recursive: true);
    trabajo.deleteSync(recursive: true);
  });

  test('.zip y .7z en carpetas de consola son juegos; en otras carpetas, no', () async {
    final c = await Catalogo.abrir(p.join(trabajo.path, 'Prueba.tteca'));
    final u = await c.anadirUnidad(datos.path, nombre: 'USB');
    final todo = <Entrada>[];
    void recorrer(int? carpeta) {
      for (final x in c.contenido(u, carpeta)) {
        todo.add(x);
        if (x.esCarpeta) recorrer(x.id);
      }
    }

    recorrer(null);
    final juego = todo.firstWhere((x) => x.nombre == 'Juego (Europe).7z');
    final mslug = todo.firstWhere((x) => x.nombre == 'mslug.zip');
    final fotos = todo.firstWhere((x) => x.nombre == 'fotos.7z');
    expect(esJuegoComprimido(c, juego), isTrue);
    expect(esJuegoArcade(c, juego), isFalse);
    expect(esJuegoComprimido(c, mslug), isTrue);
    expect(esJuegoArcade(c, mslug), isTrue);
    expect(esJuegoComprimido(c, fotos), isFalse);
    expect(plataformaDeCarpetasDe(c, juego)?.nombre, 'Super Nintendo');
    expect(u, greaterThan(0));
    c.cerrar();
  });

  test('huellas de una ROM dentro de un .7z: el CRC del índice y el nombre de dentro', () async {
    final siete = p.join(Directory.current.path, '..', 'core', 'tests', '7z', 'juego.7z');
    final h = await Catalogo.huellasRom(siete);
    expect(h['crc32'], '352441c2');
    expect(h['inner'], 'Juego (Europe).nes');
    expect(h['size'], 3);
  });
}
