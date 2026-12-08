// Varios catálogos abiertos a la vez (bloque 3). Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_varios_');
    datos = Directory.systemTemp.createTempSync('tt_varios_datos_');
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
  });
  tearDown(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  test('abrir uno no cierra los demás; cada uno conserva su árbol y sus marcas', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    final a = p.join(trabajo.path, 'Uno.tteca'), b = p.join(trabajo.path, 'Dos.tteca');
    await e.abrir(a);
    await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
    e.recargar();
    e.alternarMarca('r');
    await e.abrir(b);
    expect(e.sesiones.length, 2);
    expect(e.catalogo!.nombre, 'Dos');
    expect(e.unidades, isEmpty);
    expect(e.marcados, isEmpty);
    // Abrir otra vez el primero solo lo activa (no se duplica).
    await e.abrir(a);
    expect(e.sesiones.length, 2);
    expect(e.catalogo!.nombre, 'Uno');
    expect(e.unidades.single.nombre, 'Disco A');
    expect(e.marcados, {'r'});
    expect(e.ajustes.abiertos.length, 2);
    // El informe de lo marcado numera los catálogos por su orden.
    e.activar(e.sesiones[1]);
    e.alternarMarca('r');
    expect(e.elementosMarcados()..sort(), ['0 catalog 0', '1 catalog 0']);
    // Cerrar el activo deja el otro.
    e.cerrar(olvidar: true);
    expect(e.sesiones.length, 1);
    expect(e.catalogo!.nombre, 'Uno');
    expect(e.ajustes.abiertos, [e.catalogo!.ruta]);
    e.cerrarTodos();
    expect(e.catalogo, isNull);
  });
}
