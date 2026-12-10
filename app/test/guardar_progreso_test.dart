// Guardar y abrir con la barra de progreso: la función del progreso lleva a la ventana
// (relojes, puertos…), que no se pueden enviar al hilo que guarda. Antes daba
// «Illegal argument in isolate message: object is unsendable».
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/guardar_progreso_test.dart
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/nucleo/catalogo.dart';

void main() {
  test('guardar, guardar como y abrir con progreso', () async {
    final dir = Directory.systemTemp.createTempSync('tt_progreso_');
    // Cosas que no se pueden enviar a otro hilo, como las que lleva la ventana.
    final reloj = Timer.periodic(const Duration(hours: 1), (_) {});
    final puerto = ReceivePort();
    final avances = <double>[];
    void progreso(double v) {
      if (reloj.isActive && puerto.hashCode != 0) avances.add(v);
    }

    try {
      final ruta = p.join(dir.path, 'Prueba.tteca');
      final c = await Catalogo.abrir(ruta, progreso: progreso);
      c.crearGrupo('Discos duros');
      await c.guardar(progreso: progreso);
      await c.guardarComo(p.join(dir.path, 'Otra.tteca'), progreso: progreso);
      c.cerrar();
      final d = await Catalogo.abrir(p.join(dir.path, 'Otra.tteca'), progreso: progreso);
      expect(d.grupos().map((g) => g.nombre), contains('Discos duros'));
      d.cerrar();
      expect(avances, isNotEmpty);
      expect(await Catalogo.volumenAsync(dir.path), isNotNull);
    } finally {
      reloj.cancel();
      puerto.close();
      dir.deleteSync(recursive: true);
    }
  });
}
