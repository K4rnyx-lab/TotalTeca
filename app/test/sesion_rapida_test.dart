// Sesión rápida (acciones rápidas, 1.1): consultar catálogos sin guardar nada y sin dejar rastro.
// Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/sesion_rapida_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/pantallas/rapida.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_rapida_');
    datos = Directory.systemTemp.createTempSync('tt_rapida_datos_');
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    Directory(p.join(datos.path, 'Fotos')).createSync();
    File(p.join(datos.path, 'Fotos', 'b.jpg')).writeAsStringSync('foto');
  });
  tearDown(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  /// «Uno.tteca» con el grupo «Discos» (y dentro «Viejos» con «Disco A») y la unidad suelta «Suelta».
  Future<String> catalogoDePrueba() async {
    final ruta = p.join(trabajo.path, 'Uno.tteca');
    final c = await Catalogo.abrir(ruta);
    final g = c.crearGrupo('Discos');
    final v = c.crearGrupo('Viejos', padre: g);
    await c.anadirUnidad(datos.path, nombre: 'Disco A', grupo: v);
    await c.anadirUnidad(datos.path, nombre: 'Suelta');
    await c.guardar();
    c.cerrar();
    return ruta;
  }

  testWidgets('consultar catálogos: todo en la sesión rápida, sin rastro y sin tocar el archivo', (tester) async {
    final e = EstadoApp(Ajustes.enMemoria());
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final ruta = (await tester.runAsync(catalogoDePrueba))!;
    final bytes = File(ruta).readAsBytesSync();
    final fecha = File(ruta).lastModifiedSync();

    // Un catálogo normal abierto al lado: la sesión rápida va la primera del árbol.
    await tester.runAsync(() => e.abrir(p.join(trabajo.path, 'Mio.tteca')));
    e.ajustes.recientes.clear();
    e.ajustes.abiertos.clear();

    await tester.runAsync(() => consultarCatalogos(ctx, e, [ruta]));
    await tester.runAsync(() => consultarCatalogos(ctx, e, [ruta]));
    await tester.pump();
    final s = e.sesionRapida!;
    expect(identical(e.sesiones.first, s), isTrue);
    expect(identical(e.sesion, s), isTrue);
    expect(s.catalogo!.nombre, EstadoApp.nombreRapida);
    // Cada catálogo en un grupo con su nombre (el segundo, «Uno (2)»), con sus grupos dentro.
    final raices = [
      for (final g in s.grupos)
        if (g.padre == null) g.nombre,
    ]..sort();
    expect(raices, ['Uno', 'Uno (2)']);
    final uno = s.grupos.firstWhere((g) => g.nombre == 'Uno');
    final discos = s.gruposHijos(uno.id).single;
    expect(discos.nombre, 'Discos');
    final viejos = s.gruposHijos(discos.id).single;
    expect(s.unidadesDeGrupo(viejos.id).single.nombre, 'Disco A');
    expect(s.unidadesDeGrupo(uno.id).single.nombre, 'Suelta');
    expect(s.unidades.length, 4);
    expect(s.unidadesSinGrupo(), isEmpty);

    // Sin rastro: ni recientes, ni abiertos, ni «cambios sin guardar»; el archivo no cambia.
    expect(e.ajustes.recientes, isEmpty);
    expect(e.ajustes.abiertos, isEmpty);
    expect(e.conCambios.where((x) => x.rapida), isEmpty);
    expect(File(ruta).readAsBytesSync(), bytes);
    expect(File(ruta).lastModifiedSync(), fecha);
    expect(() => s.catalogo!.guardar(), throwsA(anything));
    expect(File(p.join(trabajo.path, '${EstadoApp.nombreRapida}.tteca')).existsSync(), isFalse);

    // Pasar: sin marcas, todo; con marcas, solo lo marcado (sin repetir lo que va dentro).
    var q = queSePasa(s);
    expect(q.todo, isTrue);
    expect([for (final g in q.grupos) g.nombre]..sort(), ['Uno', 'Uno (2)']);
    s.marcados.addAll({'g${uno.id}', 'g${discos.id}', 'u${s.unidadesDeGrupo(viejos.id).single.id}'});
    q = queSePasa(s);
    expect(q.todo, isFalse);
    expect([for (final g in q.grupos) g.nombre], ['Uno']);
    expect(q.unidades, isEmpty);
    expect(q.texto, '1 grupo');

    // Cerrar: se borra la copia de trabajo.
    final copia = s.catalogo!.rutaTrabajo;
    expect(File(copia).existsSync(), isTrue);
    e.cerrar(cual: s);
    expect(File(copia).existsSync(), isFalse);
    expect(e.sesionRapida, isNull);
    e.cerrarTodos();
  });

  test('al arrancar se borran las sesiones rápidas que quedaron atrás', () {
    final dir = Directory(p.join(Directory.systemTemp.path, 'TotalTeca'))..createSync(recursive: true);
    final vieja = File(p.join(dir.path, '${Catalogo.prefijoRapida}123$extTrabajo'))..writeAsStringSync('x');
    final otra = File(p.join(dir.path, 'otra-123$extTrabajo'))..writeAsStringSync('x');
    Catalogo.borrarRapidasViejas();
    expect(vieja.existsSync(), isFalse);
    expect(otra.existsSync(), isTrue);
    otra.deleteSync();
  });
}
