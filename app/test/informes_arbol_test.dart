// Informes «Por unidades», «Espacio» y «Lista de archivos» con el árbol para elegir qué entra.
// Necesita la biblioteca compilada: TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Informes: árbol para elegir unidades y qué listar', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_inf_arbol_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = Directory(p.join(dir.path, 'a'))..createSync();
    Directory(p.join(a.path, 'Viajes', 'Playa')).createSync(recursive: true);
    File(p.join(a.path, 'Viajes', 'Playa', 'sol.jpg')).writeAsStringSync('x');
    final b = Directory(p.join(dir.path, 'b'))..createSync();
    File(p.join(b.path, 'nota.txt')).writeAsStringSync('x');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    final c = e.catalogo!;
    final g = c.crearGrupo('Fotos');
    final ua = (await tester.runAsync(() => c.anadirUnidad(a.path, nombre: 'Disco A', grupo: g)))!;
    final ub = (await tester.runAsync(() => c.anadirUnidad(b.path, nombre: 'Disco B')))!;
    e.recargar();
    // Abierta en el catálogo: la carpeta «Playa» (dentro de «Viajes»).
    final viajes = c.contenido(ua, null).firstWhere((x) => x.nombre == 'Viajes');
    final playa = c.contenido(ua, viajes.id).firstWhere((x) => x.nombre == 'Playa');
    e.seleccionar(NodoCarpeta(playa));
    e.cambiarModulo(Modulo.informes);
    await tester.pumpAndSettle();

    // Las filas del árbol esperan por si es doble clic (que pliega o despliega).
    Future<void> clic(String texto) async {
      await tester.tap(find.text(texto).first);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    // Por unidades: sin marcar nada entran todas; marcando el grupo, solo la suya.
    expect(find.text('Entran todas las unidades de «Prueba» (2).'), findsOneWidget);
    await clic('Grupo: Fotos');
    expect(find.text('Entran 1 unidad.'), findsOneWidget);
    expect(e.marcados, {'g$g'});
    // La unidad no se despliega (aquí solo cuentan unidades).
    expect(find.text('Viajes'), findsNothing);
    await clic('Unidad: Disco B');
    expect(find.text('Entran 2 unidades.'), findsOneWidget);

    // Espacio usa la misma marca.
    await tester.tap(find.text('Espacio usado'));
    await tester.pumpAndSettle();
    expect(find.text('Entran 2 unidades.'), findsOneWidget);
    await tester.tap(find.text('Desmarcar todo'));
    await tester.pumpAndSettle();
    expect(find.text('Entran todas las unidades de «Prueba» (2).'), findsOneWidget);

    // Lista de archivos: empieza con la carpeta abierta en el catálogo, ya desplegada a la vista.
    await tester.tap(find.text('Lista de archivos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Carpeta: '), findsOneWidget);
    expect(find.text('Playa'), findsOneWidget);
    expect(find.text('sol.jpg'), findsNothing); // solo carpetas
    await clic('Unidad: Disco B');
    expect(find.text('Unidad: Disco B'), findsNWidgets(2)); // en el árbol y debajo, como elegida
    expect(e.marcados, isEmpty); // elegir qué listar no marca nada
    // Un clic en la ya elegida la quita; «Quitar la elección» también.
    await clic('Unidad: Disco B');
    expect(find.text('Unidad: Disco B'), findsOneWidget);
    expect(find.text('Quitar la elección'), findsNothing);
    await clic('Unidad: Disco B');
    await tester.tap(find.text('Quitar la elección'));
    await tester.pumpAndSettle();
    expect(find.text('Elige en el árbol la unidad o la carpeta que quieres listar.'), findsOneWidget);

    // Los informes con solo esas unidades (el núcleo, sin el diálogo de guardar).
    final f = p.join(dir.path, 'u.txt');
    await tester.runAsync(() => c.informeUnidades('unidades', 'txt', f, {ub}));
    final txt = File(f).readAsStringSync();
    expect(txt, contains('Disco B'));
    expect(txt, isNot(contains('Disco A')));
    expect(txt, contains('1 de 2 unidades'));

    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/informes_lista.png'));
      await tester.tap(find.text('Informe por unidades'));
      await tester.pumpAndSettle();
      await clic('Grupo: Fotos');
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/informes_unidades.png'));
    }
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
