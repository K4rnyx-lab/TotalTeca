// Propiedades a pantalla completa en el móvil en horizontal (pruebas de la APK 5 en el A55, 21/12/2026): los
// datos van en dos columnas para desplazar lo menos posible.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/anadir_objeto.dart';
import 'package:totalteca/pantallas/iconos.dart';
import 'package:totalteca/pantallas/propiedades.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Propiedades de una unidad en el móvil en horizontal', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(891, 411);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_prop_movil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('a');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'UNIDAD1');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();

    mostrarPropiedadesNodo(tester.element(find.byType(Scaffold).first), e, NodoUnidad(e.sesion.unidades.first.id));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final zona = find.ancestor(of: find.text('Usado'), matching: find.byType(Scrollable)).first;
    final sobra = tester.state<ScrollableState>(zona).position.maxScrollExtent;
    // En una columna sobraban unos 200 px; en dos, solo un poco del recuadro de notas.
    expect(sobra, lessThan(60), reason: 'hay que desplazar $sobra px');
    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(TotalTecaApp), matchesGoldenFile('capturas/movil_propiedades_horizontal.png'));
    }
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });

  // A55, APK 28: Propiedades de un juego añadido con su carátula, en vertical: los datos iban al lado de la carátula
  // y se partían palabra a palabra («Muestr / a CD / Bank…»). Ahora la carátula va arriba y los datos debajo.
  testWidgets('Propiedades de un juego con carátula en el móvil en vertical', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_prop_juego_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Muestra CD Bank p605.tteca'));
      await crearObjeto(
        e.sesion.catalogo!,
        const ObjetoFisico(
          nombre: 'Aventura Inventada (Super Nintendo, 1992)',
          soporte: soporteJuego,
          notas: 'Título: Aventura Inventada\nPlataforma: Super Nintendo\nCarátula: https://example.invalid/c.jpg',
        ),
        rutaGrupo: const ['Juegos', 'Super Nintendo'],
      );
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();

    mostrarPropiedadesNodo(tester.element(find.byType(Scaffold).first), e, NodoUnidad(e.sesion.unidades.first.id));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    final grupo = find.text('Muestra CD Bank p605 › Juegos › Super Nintendo');
    expect(grupo, findsOneWidget);
    // A lo ancho: la ruta cabe en una o dos líneas, no en una columna estrecha.
    expect(tester.getSize(grupo).width, greaterThan(200));
    expect(tester.getSize(grupo).height, lessThan(60));
    // Las notas, a todo el ancho debajo de su título (A55 con la APK 29: recuadro estrecho a su derecha).
    final notas = find.byWidgetPredicate((w) => w is TextField && w.minLines == 3);
    expect(tester.getSize(notas).width, greaterThan(330));
    // Y enteras: sin tope de líneas en el móvil (A55 con la APK 30: se cortaban a las 8).
    expect(tester.widget<TextField>(notas).maxLines, isNull);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });

  // A55, APK 14: el menú decía «Devolver (prestada a…)» pero Propiedades no enseñaba el préstamo, porque «Archivo más
  // reciente» ocupaba el catálogo justo antes de mirarlo.
  testWidgets('Propiedades enseña el préstamo de la unidad', (tester) async {
    final dir = Directory.systemTemp.createTempSync('tt_prop_prestamo_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('a');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'UNIDAD2');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    final u = e.sesion.unidades.first.id;
    e.catalogo!.prestar(u, e.catalogo!.crearPersona('Persona Prueba'));
    e.verCatalogo();
    await tester.pumpAndSettle();

    mostrarPropiedadesNodo(tester.element(find.byType(Scaffold).first), e, NodoUnidad(u));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.text('Prestada'), findsOneWidget);
    expect(find.textContaining('Persona Prueba'), findsWidgets);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });
}
