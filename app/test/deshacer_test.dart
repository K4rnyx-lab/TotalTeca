// Deshacer y rehacer (Ctrl+Z / Ctrl+Y y los botones de la barra). Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Ctrl+Z deshace sin preguntar y «Rehacer» / Ctrl+Y lo vuelve a hacer', (tester) async {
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
      await tester.pump();
      await esperar();
    }

    // Ctrl+Z deshace sin preguntar (como en Word) y el aviso de abajo trae «Rehacer».
    await atajo(LogicalKeyboardKey.keyZ);
    expect(find.byType(AlertDialog), findsNothing);
    await esperar();
    await tester.pumpAndSettle();
    expect(e.grupos, isEmpty);
    expect(find.text('Deshecho: «Crear el grupo «Fotos»»'), findsOneWidget);
    expect(c.historial.rehacer, 'Crear el grupo «Fotos»');
    expect(c.historial.deshacer, 'Añadir «Disco A»');

    // El botón «Rehacer» del aviso lo vuelve a hacer.
    await tester.tap(find.widgetWithText(SnackBarAction, 'Rehacer'));
    await tester.pump();
    await esperar();
    await tester.pumpAndSettle();
    expect(e.grupos.map((g) => g.nombre), ['Fotos']);

    // Ctrl+Y no tiene nada que rehacer; deshacer dos veces quita también la unidad añadida (y su
    // contenido de la búsqueda).
    await atajo(LogicalKeyboardKey.keyY);
    await tester.pump(const Duration(seconds: 1)); // el aviso anterior se va y entra el nuevo
    expect(find.text('No hay nada que rehacer.'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await atajo(LogicalKeyboardKey.keyZ);
      await esperar();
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
      await tester.pump();
      await esperar();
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

    // Pegar otra vez en «Fotos», donde ya hay una «Disco A»: ofrece juntarla con la existente.
    await atajo(LogicalKeyboardKey.keyV);
    expect(find.text('Ya hay una unidad con ese nombre'), findsOneWidget);
    expect(find.text('Cambiar el nombre a «Disco A (2)»'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Juntar con la existente'));
    await esperar();
    expect(e.unidades.length, 2); // no se crea «Disco A (2)»
    expect(c.historial.deshacer, startsWith('Juntar «Disco A»'));
    await atajo(LogicalKeyboardKey.keyZ);
    await esperar();
    expect(c.historial.deshacer, 'Copiar «Disco A»');

    // «Pegar» también en el botón derecho del hueco del árbol y del hueco de la lista.
    final arbol = find.bySemanticsLabel('Árbol del catálogo');
    await tester.tapAt(
      tester.getBottomLeft(arbol) + const Offset(40, -20),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pegar «Disco A» en «Prueba»'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1100, 450), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Pegar «Disco A»'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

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
    await esperar();
    expect(e.unidadesSinGrupo().map((x) => x.id), [u]);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
