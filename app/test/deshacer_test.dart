// Deshacer y rehacer (Ctrl+Z / Ctrl+Y y los botones de la barra). Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Ctrl+Z deshace (tras preguntar) y Ctrl+Y rehace', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_deshacer_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'playa.jpg')).writeAsStringSync('x');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    final c = e.catalogo!;
    await tester.runAsync(() => c.anadirUnidad(datos.path, nombre: 'Disco A'));
    c.crearGrupo('Fotos');
    e.recargar();
    e.verCatalogo();
    await tester.pumpAndSettle();
    expect(find.text('Fotos'), findsWidgets);
    expect(c.historial.deshacer, 'Crear el grupo «Fotos»');

    Future<void> esperar() async {
      for (var i = 0; i < 100 && e.tarea != null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pump();
    }

    Future<void> atajo(LogicalKeyboardKey k) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(k);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    // Ctrl+Z pregunta; Cancelar no cambia nada.
    await atajo(LogicalKeyboardKey.keyZ);
    expect(find.textContaining('¿Deshacer «Crear el grupo «Fotos»»?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(e.grupos.map((g) => g.nombre), ['Fotos']);

    // Intro confirma (el botón Deshacer tiene el foco).
    await atajo(LogicalKeyboardKey.keyZ);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await esperar();
    await tester.pumpAndSettle();
    expect(e.grupos, isEmpty);
    expect(find.text('Deshecho: «Crear el grupo «Fotos»»'), findsOneWidget);
    expect(c.historial.rehacer, 'Crear el grupo «Fotos»');
    expect(c.historial.deshacer, 'Añadir «Disco A»');

    // Ctrl+Y lo vuelve a hacer.
    await atajo(LogicalKeyboardKey.keyY);
    await tester.tap(find.widgetWithText(FilledButton, 'Rehacer'));
    await tester.pump();
    await esperar();
    await tester.pumpAndSettle();
    expect(e.grupos.map((g) => g.nombre), ['Fotos']);

    // Deshacer dos veces quita también la unidad añadida (y su contenido de la búsqueda).
    for (var i = 0; i < 2; i++) {
      await atajo(LogicalKeyboardKey.keyZ);
      await tester.tap(find.widgetWithText(FilledButton, 'Deshacer'));
      await tester.pump();
      await esperar();
      await tester.pumpAndSettle();
    }
    expect(e.unidades, isEmpty);
    expect(await tester.runAsync(() => c.buscar('playa')), isEmpty);
    expect(c.cambiosSinGuardar, isTrue);

    // Escribiendo en una casilla de texto, Ctrl+Z es de ese texto (no pregunta nada).
    e.cambiarModulo(Modulo.buscar);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await atajo(LogicalKeyboardKey.keyY);
    expect(find.byType(AlertDialog), findsNothing);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Ctrl+C / Ctrl+X / Ctrl+V copian, mueven y se deshacen', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_pegar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    Directory(p.join(datos.path, 'Viajes')).createSync();
    File(p.join(datos.path, 'Viajes', 'playa.jpg')).writeAsStringSync('x');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    final c = e.catalogo!;
    final u = (await tester.runAsync(() => c.anadirUnidad(datos.path, nombre: 'Disco A')))!;
    final g = c.crearGrupo('Fotos');
    e.recargar();
    e.verCatalogo();
    await tester.pumpAndSettle();

    Future<void> esperar() async {
      for (var i = 0; i < 100 && e.tarea != null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    Future<void> atajo(LogicalKeyboardKey k) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(k);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    // Pegar sin haber copiado nada: solo avisa.
    await atajo(LogicalKeyboardKey.keyV);
    expect(find.textContaining('No hay nada copiado'), findsOneWidget);

    // Copiar la unidad y pegarla en «Fotos»: pregunta y hace una copia.
    e.seleccionar(NodoUnidad(u));
    await atajo(LogicalKeyboardKey.keyC);
    expect(find.textContaining('Copiado: «Disco A»'), findsOneWidget);
    e.seleccionar(NodoGrupo(g));
    await atajo(LogicalKeyboardKey.keyV);
    expect(find.textContaining('¿Copiar «Disco A» en el grupo «Fotos»?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Copiar'));
    await esperar();
    expect(e.unidades.length, 2);
    expect(e.unidadesDeGrupo(g).map((x) => x.nombre), ['Disco A']);
    expect(c.historial.deshacer, 'Copiar «Disco A»');

    // Cortar la original (en «Sin grupo») y pegarla en «Fotos»: la mueve.
    e.seleccionar(NodoUnidad(u));
    await atajo(LogicalKeyboardKey.keyX);
    e.seleccionar(NodoGrupo(g));
    await atajo(LogicalKeyboardKey.keyV);
    expect(find.textContaining('¿Mover «Disco A» al grupo «Fotos»?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Mover'));
    await esperar();
    expect(e.unidadesSinGrupo(), isEmpty);
    expect(e.unidadesDeGrupo(g).length, 2);

    // Ctrl+Z deshace el movimiento: vuelve a «Sin grupo».
    await atajo(LogicalKeyboardKey.keyZ);
    await tester.tap(find.widgetWithText(FilledButton, 'Deshacer'));
    await esperar();
    expect(e.unidadesSinGrupo().map((x) => x.id), [u]);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
