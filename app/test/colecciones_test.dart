// Colecciones (.ttcol): guardar la lista de catálogos, encontrarlos aunque se mueva la carpeta,
// abrirlos todos de una vez y quitar de la colección los que faltan (con confirmación).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/colecciones.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  test('rutas relativas: la colección sigue valiendo si se mueve la carpeta entera', () {
    final dir = Directory.systemTemp.createTempSync('tt_col_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = Directory(p.join(dir.path, 'Catálogos'))..createSync();
    for (final n in ['Música', 'Películas']) {
      File(p.join(a.path, '$n.tteca')).writeAsStringSync('x');
    }
    final col = p.join(a.path, 'Casa.ttcol');
    escribirColeccion(col, [p.join(a.path, 'Música.tteca'), p.join(a.path, 'Películas.tteca')]);
    expect(leerColeccion(col).map((x) => x.$2), [true, true]);
    // Se mueve la carpeta con todo: la colección encuentra los catálogos por su ruta relativa.
    final b = a.renameSync(p.join(dir.path, 'Movido'));
    final lista = leerColeccion(p.join(b.path, 'Casa.ttcol'));
    expect(lista.map((x) => p.basename(x.$1)), ['Música.tteca', 'Películas.tteca']);
    expect(lista.map((x) => x.$2), [true, true]);
    // Un catálogo borrado sale como no encontrado.
    File(p.join(b.path, 'Películas.tteca')).deleteSync();
    expect(leerColeccion(p.join(b.path, 'Casa.ttcol')).map((x) => x.$2), [true, false]);
    // Un archivo que no es una colección da un error claro.
    final otro = File(p.join(dir.path, 'otro.ttcol'))..writeAsStringSync('hola');
    expect(() => leerColeccion(otro.path), throwsA(contains('no es una colección')));
  });

  testWidgets('abrir una colección abre todos sus catálogos y ofrece quitar los que faltan', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_col2_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final rutas = [
      for (final n in ['Uno', 'Dos']) p.join(dir.path, '$n.tteca'),
    ];
    await tester.runAsync(() async {
      final e0 = EstadoApp(Ajustes.enMemoria());
      for (final r in rutas) {
        await e0.abrir(r);
        await e0.catalogo!.guardar();
      }
      e0.cerrarTodos();
    });
    final col = p.join(dir.path, 'Casa.ttcol');
    escribirColeccion(col, [...rutas, p.join(dir.path, 'Borrado.tteca')]);

    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    e.conectadas.parar();
    await tester.pump();
    final ctx = tester.element(find.byType(Scaffold).first);

    var hecho = false;
    abrirColeccion(ctx, e, col).then((_) => hecho = true);
    for (var i = 0; i < 100 && find.textContaining(RegExp('Quitarlos? de la colección')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(e.sesiones.map((s) => s.catalogo!.nombre), ['Uno', 'Dos']);
    expect(e.catalogo!.nombre, 'Uno'); // se queda en el primero de la colección
    expect(find.text('Falta un catálogo de la colección'), findsOneWidget);
    await tester.tap(find.textContaining(RegExp('Quitarlos? de la colección')));
    for (var i = 0; i < 100 && !hecho; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(hecho, isTrue);
    expect(leerColeccion(col).map((x) => p.basename(x.$1)), ['Uno.tteca', 'Dos.tteca']);
    expect(e.ajustes.coleccionesRecientes, [col]);

    // En Inicio sale en «Colecciones recientes» con el número de catálogos.
    e.verInicio();
    await tester.pump();
    expect(find.text('Colecciones recientes'), findsOneWidget);
    // Hay catálogos y colecciones recientes: van en dos pestañas.
    await tester.tap(find.text('Colecciones recientes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 catálogos'), findsOneWidget);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
