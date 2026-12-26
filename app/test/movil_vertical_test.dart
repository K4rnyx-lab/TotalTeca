// Móvil en vertical (Android, 411×891): Informes y Préstamos sin palabras partidas ni nada fuera de la pantalla.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/ayuda.dart';

import 'fuentes_prueba.dart';
import 'pantallas_pequenas_test.dart' show conectadasDePrueba;

Future<void> esperar(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Informes y Préstamos en el móvil en vertical', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(411, 891);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_movil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.catalogo!.crearGrupo('Discos duros');
    e.recargar();
    await esperar(t);

    e.cambiarModulo(Modulo.informes);
    await esperar(t);
    expect(t.takeException(), isNull);
    // La lista de tipos va plegada: su título dice el elegido.
    expect(find.textContaining('Tipo de informe:'), findsOneWidget);
    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(TotalTecaApp), matchesGoldenFile('capturas/movil_informes.png'));
    }

    e.verPrestamos(pestana: 0);
    await esperar(t);
    expect(t.takeException(), isNull);
    expect(find.text('Importar…'), findsOneWidget);
    final r = t.getRect(find.text('Importar…'));
    expect(r.right <= 411, isTrue, reason: '«Importar…» se sale: $r');
    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(TotalTecaApp), matchesGoldenFile('capturas/movil_prestamos.png'));
    }
    // Pestaña Préstamos: «Sin devolver» en una sola línea (en el A55 salía en dos, cortada).
    e.verPrestamos(pestana: 1);
    await esperar(t);
    expect(t.takeException(), isNull);
    final alto = t.getRect(find.text('Vencidos')).height;
    for (final texto in ['Sin devolver', 'Vencidos', 'Todos (historial)']) {
      final r = t.getRect(find.text(texto));
      expect(r.height <= alto * 1.2, isTrue, reason: '«$texto» en más de una línea: $r');
      expect(r.right <= 411, isTrue, reason: '«$texto» se sale: $r');
    }
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Informes en el móvil en horizontal: girar conserva el tipo y se llega a «Incluir subcarpetas»', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(891, 411);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_movil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.catalogo!.crearGrupo('Discos duros');
    e.recargar();
    await esperar(t);
    e.cambiarModulo(Modulo.informes);
    await esperar(t);
    await t.tap(find.text('Lista de archivos').first);
    await esperar(t);
    final casilla = find.text('Incluir subcarpetas');
    // La lista del panel de opciones (la de «Formato»; dentro va otra, la de unidades o carpetas).
    final panel = find.byWidget(
      find.ancestor(of: find.text('Formato'), matching: find.byType(ListView)).evaluate().first.widget,
    );
    await t.dragUntilVisible(casilla, panel, const Offset(0, -80));
    await esperar(t);
    final r = t.getRect(casilla);
    expect(r.bottom <= 411, isTrue, reason: '«Incluir subcarpetas» no se alcanza: $r');
    await t.tap(casilla);
    await esperar(t);
    expect(t.takeException(), isNull);

    // Girar a vertical y volver: sigue «Lista de archivos».
    t.view.physicalSize = const Size(411, 891);
    await esperar(t);
    expect(find.textContaining('Tipo de informe: Lista de archivos'), findsOneWidget);
    t.view.physicalSize = const Size(891, 411);
    await esperar(t);
    expect(find.text('Qué listar', skipOffstage: false), findsOneWidget);
    expect(t.takeException(), isNull);
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Ayuda en el móvil: la flecha y la X cierran', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(411, 891);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await esperar(t);
    for (final boton in ['Atrás', 'Cerrar']) {
      final ctx = t.element(find.byType(Scaffold).first);
      unawaited(mostrarAyudaCompleta(ctx));
      await esperar(t);
      expect(find.byType(VentanaAyuda), findsOneWidget);
      await t.tap(find.descendant(of: find.byType(VentanaAyuda), matching: find.byTooltip(boton)).first);
      await esperar(t);
      expect(find.byType(VentanaAyuda), findsNothing, reason: 'no cierra con «$boton»');
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Aviso de unidad conectada en el móvil en vertical: el texto a lo ancho y los botones debajo', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(411, 891);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_movil_aviso_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    final una = conectadasDePrueba().first;
    e.conectadas.lista = [una];
    e.conectadas.alCambiar!([una], {});
    await esperar(t);
    expect(t.takeException(), isNull);
    // Antes salía letra a letra: el texto era altísimo y estrechísimo.
    final texto = find.textContaining('Se ha conectado');
    expect(texto, findsOneWidget);
    final r = t.getRect(texto);
    expect(r.width > 200, isTrue, reason: 'texto del aviso demasiado estrecho: $r');
    expect(r.height < 120, isTrue, reason: 'texto del aviso demasiado alto: $r');
    final boton = t.getRect(find.text('Añadir al catálogo…').first);
    expect(boton.top >= r.bottom - 1, isTrue, reason: 'los botones van debajo del texto');
    expect(boton.right <= 411, isTrue);
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Unidad conectada con «¿Añadir otra?» abierta: su aviso sale al cerrarla', (t) async {
    final dir = Directory.systemTemp.createTempSync('tt_aplazado_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    final dos = conectadasDePrueba().take(2).toList();
    e.anadiendoSeguido = true;
    e.conectadas.lista = dos;
    e.conectadas.alCambiar!(dos, {});
    await esperar(t);
    expect(find.textContaining('Se ha conectado'), findsNothing);
    // Al cerrar, la elegida para añadir a continuación no lleva aviso; la otra sí.
    e.anadiendoSeguido = false;
    e.alTerminarSeguido!(dos.first.raiz);
    await esperar(t);
    expect(find.textContaining('Se ha conectado'), findsOneWidget);
    e.cerrarTodos();
  });

  testWidgets('Árbol en el móvil: la flecha se acierta con el dedo en todo su hueco', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(411, 891);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_movil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.catalogo!.crearGrupo('Discos duros');
    e.recargar();
    e.verCatalogo();
    await esperar(t);
    expect(find.text('Discos duros'), findsOneWidget);
    final flecha = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('flecha '),
    );
    expect(flecha, findsOneWidget);
    final r = t.getRect(flecha);
    // En el A55 (APK 15) solo respondía el dibujo de 18 px: ahora todo el hueco, a todo el alto de la fila.
    expect(r.width >= 36 && r.height >= 36, isTrue, reason: 'La flecha es muy pequeña: $r');
    await t.tapAt(r.bottomLeft + const Offset(2, -2));
    await esperar(t);
    expect(find.text('Discos duros'), findsNothing, reason: 'Tocar el borde del hueco no pliega');
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });
}
