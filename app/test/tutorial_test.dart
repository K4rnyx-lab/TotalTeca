// Visita guiada (tutorial inicial): se recorre entera en ventanas pequeñas, sin nada fuera de la ventana;
// sin catálogo abierto usa el catálogo de ejemplo y lo cierra al terminar sin dejar rastro (ni en
// recientes ni en abiertos); con un catálogo propio lo usa a él; Esc la cierra en cualquier paso.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/tutorial.dart';

import 'fuentes_prueba.dart';

/// Zona que señala cada paso (null = globo en el centro).
const zonas = <String?>[
  null,
  'inicio_tarjetas',
  'inicio_unidades',
  'modulos',
  'arbol',
  'lista',
  'anadir',
  'buscar',
  'guardar',
  'ayuda',
];

/// Zonas pequeñas: el globo no debe taparlas.
const pequenas = {'anadir', 'guardar', 'buscar', 'ayuda', 'modulos'};

Future<void> esperar(WidgetTester t) async {
  for (var i = 0; i < 25; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Pasos en dos tiempos (recuadro y luego la zona con un mensaje): el 2 y el 3.
const dosTiempos = {1, 2};

/// «Siguiente» desde el paso [n]; en los de dos tiempos, comprueba también el segundo tiempo.
Future<void> avanzar(WidgetTester t, int n) async {
  if (dosTiempos.contains(n)) {
    await t.tap(find.text('Siguiente'));
    await esperar(t);
    expect(find.byKey(const ValueKey('globo_visita')), findsNothing);
    final ventana = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
    final m = t.getRect(find.byKey(const ValueKey('mensaje_visita')));
    expect(
      ventana.contains(m.topLeft) && ventana.contains(m.bottomRight - const Offset(0.1, 0.1)),
      isTrue,
      reason: 'el mensaje del paso ${n + 1} se sale de la ventana: $m',
    );
    final r = claveVisita(zonas[n]!).currentContext!.findRenderObject() as RenderBox;
    expect((r.localToGlobal(Offset.zero) & r.size).overlaps(m), isFalse, reason: 'el mensaje tapa la zona');
  }
  await t.tap(find.text(n == zonas.length - 1 ? 'Terminar' : 'Siguiente'));
  await esperar(t);
  // Al pasar a la segunda parte se abre el catálogo de ejemplo, que en algunos equipos (Windows de GitHub)
  // tarda más: se espera a que salga el paso siguiente (hasta unos segundos) en vez de un tiempo fijo.
  final siguiente = find.text('Paso ${n + 2} de ${zonas.length}');
  for (var i = 0; i < 150 && n < zonas.length - 1 && siguiente.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void comprobarPaso(WidgetTester t, int n) {
  expect(find.text('Paso ${n + 1} de ${zonas.length}'), findsOneWidget, reason: 'paso ${n + 1}');
  final ventana = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  final globo = t.getRect(find.byKey(const ValueKey('globo_visita')));
  expect(
    ventana.contains(globo.topLeft) && ventana.contains(globo.bottomRight - const Offset(0.1, 0.1)),
    isTrue,
    reason: 'el globo del paso ${n + 1} se sale de la ventana: $globo',
  );
  final zona = zonas[n];
  if (zona == null) return;
  final ctx = claveVisita(zona).currentContext;
  expect(ctx, isNotNull, reason: 'no se encuentra la zona «$zona» del paso ${n + 1}');
  if (pequenas.contains(zona)) {
    final r = (ctx!.findRenderObject() as RenderBox);
    final z = r.localToGlobal(Offset.zero) & r.size;
    expect(z.overlaps(globo), isFalse, reason: 'el globo $globo tapa la zona «$zona» $z');
  }
}

void main() {
  setUpAll(cargarFuentesReales);
  tactil();

  for (final (tam, escala) in const [(Size(800, 600), 1.0), (Size(800, 600), 1.3), (Size(1024, 600), 1.0)]) {
    testWidgets('visita entera sin catálogo, ${tam.width.toInt()}×${tam.height.toInt()} texto $escala', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      t.view.physicalSize = tam;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final ajustes = Ajustes.enMemoria()
        ..abrirUltimos = false
        ..escalaTexto = escala
        ..tutorialVisto = false;
      final e = EstadoApp(ajustes);
      await t.pumpWidget(TotalTecaApp(estado: e));
      await esperar(t);
      // Primer arranque: sale sola.
      expect(ajustes.tutorialVisto, isTrue);
      for (var n = 0; n < zonas.length; n++) {
        comprobarPaso(t, n);
        // Capturas para revisar a ojo (test/capturas, no se suben).
        if (const bool.fromEnvironment('CAPTURAS') && escala == 1.0) {
          await expectLater(
            find.byType(TotalTecaApp),
            matchesGoldenFile('capturas/visita_${tam.width.toInt()}_${n + 1}.png'),
          );
        }
        if (n >= 3) {
          expect(e.sesiones.single.ejemplo, isTrue);
          expect(e.catalogo!.nombre, nombreEjemplo);
        } else {
          expect(e.sesiones, isEmpty);
        }
        await avanzar(t, n);
      }
      expect(find.byKey(const ValueKey('globo_visita')), findsNothing);
      expect(e.sesiones, isEmpty);
      expect(ajustes.recientes, isEmpty);
      expect(ajustes.abiertos, isEmpty);
      expect(e.enInicio || e.catalogo == null, isTrue);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('Anterior vuelve a Inicio y cierra el ejemplo; Esc cierra la visita', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    t.view.physicalSize = const Size(1024, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.pump();
    // Desde el botón de Inicio.
    await t.tap(find.text('Ver el tutorial'));
    await esperar(t);
    for (var n = 0; n < 4; n++) {
      await avanzar(t, n);
    }
    comprobarPaso(t, 4);
    expect(e.sesiones.single.ejemplo, isTrue);
    await t.tap(find.text('Anterior'));
    await esperar(t);
    await t.tap(find.text('Anterior'));
    await esperar(t);
    comprobarPaso(t, 2);
    expect(e.sesiones, isEmpty);
    expect(e.enInicio || e.catalogo == null, isTrue);
    // Con las flechas del teclado también (el paso 3 va en dos tiempos: la primera flecha enseña la zona).
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await esperar(t);
    expect(find.byKey(const ValueKey('mensaje_visita')), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await esperar(t);
    comprobarPaso(t, 2);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await esperar(t);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await esperar(t);
    comprobarPaso(t, 3);
    expect(e.sesiones.single.ejemplo, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await esperar(t);
    expect(find.byKey(const ValueKey('globo_visita')), findsNothing);
    expect(e.sesiones, isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('con un catálogo propio abierto, la visita lo usa a él y lo deja como estaba', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    t.view.physicalSize = const Size(1024, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_visita_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Mis discos.tteca'));
    });
    e.catalogo!.crearGrupo('Discos duros');
    e.recargar();
    await t.pump();
    final ctx = t.element(find.byType(Scaffold).first);
    // ignore: unawaited_futures
    verVisitaGuiada(ctx, e);
    await esperar(t);
    for (var n = 0; n < zonas.length; n++) {
      comprobarPaso(t, n);
      expect(e.sesiones.single.ejemplo, isFalse);
      if (n == 3) expect(find.textContaining('tu catálogo «Mis discos»'), findsOneWidget);
      await avanzar(t, n);
    }
    expect(e.sesiones.single.catalogo!.nombre, 'Mis discos');
    expect(e.enInicio, isFalse);
    expect(e.modulo, Modulo.catalogo);
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });
}

/// En Android (táctil) la visita no enseña las unidades conectadas ni «Añadir unidad»: 8 pasos.
const zonasTactil = <String?>[null, 'inicio_tarjetas', 'modulos', 'arbol', 'lista', 'buscar', 'guardar', 'ayuda'];

void tactil() {
  for (final (tam, barra) in const [
    (Size(411, 891), 0.0),
    (Size(891, 411), 0.0),
    (Size(1280, 800), 0.0),
    (Size(1280, 800), 25.0),
    (Size(800, 1280), 25.0),
  ]) {
    testWidgets('visita en Android, ${tam.width.toInt()}×${tam.height.toInt()}, barra de estado $barra', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      t.view.physicalSize = tam;
      t.view.devicePixelRatio = 1;
      // Tabletas con la barra de estado a la vista: la visita va dentro del SafeArea.
      t.view.padding = FakeViewPadding(top: barra);
      addTearDown(t.view.reset);
      final ajustes = Ajustes.enMemoria()
        ..abrirUltimos = false
        ..tutorialVisto = false;
      final e = EstadoApp(ajustes);
      await t.pumpWidget(TotalTecaApp(estado: e));
      await esperar(t);
      final ventana = Offset.zero & tam;
      for (var n = 0; n < zonasTactil.length; n++) {
        expect(find.text('Paso ${n + 1} de ${zonasTactil.length}'), findsOneWidget, reason: 'paso ${n + 1}');
        final globo = t.getRect(find.byKey(const ValueKey('globo_visita')));
        expect(
          ventana.contains(globo.topLeft) && ventana.contains(globo.bottomRight - const Offset(0.1, 0.1)),
          isTrue,
          reason: 'el globo del paso ${n + 1} se sale: $globo',
        );
        final zona = zonasTactil[n];
        if (zona != null) {
          final ctx = claveVisita(zona).currentContext;
          expect(ctx, isNotNull, reason: 'no se encuentra la zona «$zona»');
          final r = ctx!.findRenderObject() as RenderBox;
          final z = r.localToGlobal(Offset.zero) & r.size;
          expect(z.overlaps(ventana), isTrue, reason: 'la zona «$zona» está fuera de la pantalla: $z');
          final senalada = zonaSenaladaVisita;
          expect(senalada, isNotNull, reason: 'no se señala la zona «$zona»');
          expect(
            (senalada!.top - z.top).abs() < 1 && (senalada.left - z.left).abs() < 1,
            isTrue,
            reason: 'la zona «$zona» se señala descentrada: $senalada en vez de $z',
          );
        }
        if (const bool.fromEnvironment('CAPTURAS')) {
          await expectLater(
            find.byType(TotalTecaApp),
            matchesGoldenFile('capturas/visita_android_${tam.width.toInt()}_${n + 1}.png'),
          );
        }
        if (n == 1) {
          await t.tap(find.text('Siguiente'));
          await esperar(t);
        }
        await t.tap(find.text(n == zonasTactil.length - 1 ? 'Terminar' : 'Siguiente'));
        await esperar(t);
        final siguiente = find.text('Paso ${n + 2} de ${zonasTactil.length}');
        for (var i = 0; i < 150 && n < zonasTactil.length - 1 && siguiente.evaluate().isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      expect(find.byKey(const ValueKey('globo_visita')), findsNothing);
      expect(e.sesiones, isEmpty);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
