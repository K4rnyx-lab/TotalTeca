// Al catalogar no se leen System Volume Information, papeleras… salvo con la casilla «Incluir las carpetas del sistema».
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/carpetas_sistema_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';

void main() {
  test('System Volume Information y la papelera no se leen salvo que se pida', () async {
    final dir = Directory.systemTemp.createTempSync('tt_sistema_');
    addTearDown(() {
      Catalogo.incluirSistema = false;
      dir.deleteSync(recursive: true);
    });
    final disco = Directory(p.join(dir.path, 'disco'))..createSync();
    for (final n in ['System Volume Information', r'$RECYCLE.BIN', 'Fotos']) {
      final d = Directory(p.join(disco.path, n))..createSync();
      File(p.join(d.path, 'a.dat')).writeAsStringSync('x');
    }
    final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
    addTearDown(c.cerrar);
    Catalogo.incluirSistema = false;
    final sin = await c.anadirUnidad(disco.path, nombre: 'Sin');
    expect(c.contenido(sin, null).map((x) => x.nombre), ['Fotos']);
    Catalogo.incluirSistema = true;
    final con = await c.anadirUnidad(disco.path, nombre: 'Con');
    expect(c.contenido(con, null).map((x) => x.nombre).toSet(), {
      'System Volume Information',
      r'$RECYCLE.BIN',
      'Fotos',
    });
  });
}
