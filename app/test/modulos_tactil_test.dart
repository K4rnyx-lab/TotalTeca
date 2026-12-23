// Pantallas táctiles (Android, diseño aprobado el 20/12/2026): módulos abajo en el móvil en vertical, en una
// columna a la izquierda en horizontal y en la tableta; «Más» en el móvil; nada desbordado.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/ventana.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  Future<EstadoApp> montar(WidgetTester tester, Size tam) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = tam;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_tactil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      final s = await e.abrirRapida();
      await s.catalogo!.anadirUnidad(dir.path, nombre: 'Disco');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesionRapida!);
    e.verCatalogo();
    await tester.pumpAndSettle();
    return e;
  }

  Future<void> terminar(WidgetTester tester, EstadoApp e) async {
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  }

  testWidgets('móvil en vertical: barra abajo y «Más»', (tester) async {
    final e = await montar(tester, const Size(412, 860));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(ColumnaModulos), findsNothing);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Buscar')));
    await tester.pumpAndSettle();
    expect(e.modulo, Modulo.buscar);
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estadísticas'));
    await tester.pumpAndSettle();
    expect(e.modulo, Modulo.estadisticas);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Inicio')));
    await tester.pumpAndSettle();
    expect(e.enInicio, isTrue);
    expect(tester.takeException(), isNull);
    await terminar(tester, e);
  });

  testWidgets('móvil en horizontal: columna corta a la izquierda', (tester) async {
    final e = await montar(tester, const Size(860, 412));
    expect(find.byType(ColumnaModulos), findsOneWidget);
    expect(find.text('Más'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await terminar(tester, e);
  });

  for (final tam in const [Size(1280, 800), Size(800, 1280)]) {
    testWidgets('tableta $tam: todos los módulos a la izquierda', (tester) async {
      final e = await montar(tester, tam);
      expect(find.byType(ColumnaModulos), findsOneWidget);
      expect(find.text('Préstamos'), findsOneWidget);
      expect(find.text('Más'), findsNothing);
      await tester.tap(find.text('Duplicados'));
      await tester.pumpAndSettle();
      expect(e.modulo, Modulo.duplicados);
      expect(tester.takeException(), isNull);
      await terminar(tester, e);
    });
  }

  testWidgets('tableta en vertical: el nombre del módulo también responde, no solo el dibujo', (tester) async {
    final e = await montar(tester, const Size(800, 1280));
    final riel = find.byType(ColumnaModulos);
    for (final (texto, modulo) in const [
      ('Duplicados', Modulo.duplicados),
      ('Estadísticas', Modulo.estadisticas),
      ('Buscar', Modulo.buscar),
      ('Préstamos', Modulo.prestamos),
    ]) {
      final r = tester.getRect(find.descendant(of: riel, matching: find.text(texto)));
      // Abajo del nombre y a la izquierda: donde suele caer el dedo.
      await tester.tapAt(Offset(r.left + 2, r.bottom - 1));
      await tester.pumpAndSettle();
      expect(e.modulo, modulo, reason: 'tocar el nombre $texto');
    }
    await terminar(tester, e);
  });

  testWidgets('tableta: también responde la esquina del rectángulo de cada módulo', (tester) async {
    final e = await montar(tester, const Size(800, 1280));
    final columna = find.byType(ColumnaModulos);
    for (final (texto, modulo) in const [('Informes', Modulo.informes), ('Duplicados', Modulo.duplicados)]) {
      final boton = find.ancestor(
        of: find.descendant(of: columna, matching: find.text(texto)),
        matching: find.byType(InkWell),
      );
      final r = tester.getRect(boton.first);
      await tester.tapAt(r.topLeft + const Offset(3, 3));
      await tester.pumpAndSettle();
      expect(e.modulo, modulo, reason: 'esquina de $texto');
    }
    await terminar(tester, e);
  });
}
