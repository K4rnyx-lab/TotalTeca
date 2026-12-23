// Inicio a pantalla completa (1920×1000, como una ventana maximizada en un monitor Full HD, y 1366×728 en un portátil) con
// 8 catálogos y 8 colecciones recientes, 6 unidades conectadas y un catálogo abierto: tiene que caber todo sin desplazar.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/inicio.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  for (final tam in const [Size(1920, 1000), Size(1366, 728)]) {
    testWidgets('Inicio cabe sin barra a pantalla completa (${tam.width.toInt()}×${tam.height.toInt()})', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_inicio_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final e = EstadoApp(
        Ajustes.enMemoria()
          ..abrirUltimos = false
          ..recientes = [for (var i = 0; i < 8; i++) 'C:\\Usuarios\\Alguien\\Documentos\\Catálogo $i.tteca']
          ..coleccionesRecientes = [
            for (var i = 0; i < 8; i++) 'C:\\Usuarios\\Alguien\\Documentos\\Colección $i.ttcol',
          ],
      );
      await tester.pumpWidget(TotalTecaApp(estado: e));
      await tester.runAsync(() => e.abrir(p.join(dir.path, 'Mi catálogo.tteca')));
      if (const bool.fromEnvironment('CAPTURAS')) {
        await tester.runAsync(() => e.abrir(p.join(dir.path, 'Películas.tteca')));
      }
      e.verInicio();
      e.conectadas.lista = [
        for (var i = 0; i < 6; i++)
          UnidadConectada(
            '${String.fromCharCode(68 + i)}:\\',
            Volumen.desdeJson({
              'root': '${String.fromCharCode(68 + i)}:\\',
              'label': 'Unidad $i',
              'serial': 'ABCD-${1000 + i}',
              'filesystem': 'NTFS',
              'media_type': i % 4,
              'capacity': 64000000000,
              'free': 1000000000 * (i + 1),
              'external': i.isOdd,
            }),
            null,
          ),
      ];
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      e.conectadas.notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final desplazable = tester.state<ScrollableState>(find.byType(Scrollable).first);
      expect(desplazable.position.maxScrollExtent, 0, reason: 'Inicio necesita desplazarse');
      // Las dos listas de recientes, en pestañas.
      expect(find.text('Colecciones recientes'), findsOneWidget);
      // El catálogo abierto sale en la pestaña «Abiertos», que es la elegida.
      if (!const bool.fromEnvironment('CAPTURAS')) {
        expect(find.text('Abiertos (1)'), findsOneWidget);
        expect(find.text('Continuar'), findsOneWidget);
      }
      // Los dos recuadros de abajo, con el mismo alto.
      final cuadros = find.descendant(of: find.byType(FilaMismoAlto), matching: find.byType(Card));
      expect(tester.getSize(cuadros.first).height, tester.getSize(cuadros.last).height);
      if (const bool.fromEnvironment('CAPTURAS')) {
        await expectLater(find.byType(TotalTecaApp), matchesGoldenFile('capturas/inicio_${tam.width.toInt()}.png'));
      }
      e.cerrarTodos();
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('En el móvil, la flecha de «Continuar» se ve sobre el botón verde claro', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_inicio_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Mi catálogo.tteca')));
    e.verInicio();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final boton = find.byTooltip('Continuar');
    expect(boton, findsOneWidget);
    final icono = tester.widget<Icon>(find.descendant(of: boton, matching: find.byType(Icon)));
    final esquema = Theme.of(tester.element(boton)).colorScheme;
    // En la APK 15 (Flutter 3.32) la flecha salía con el color oscuro de la fila, casi invisible.
    expect(icono.color, esquema.onSecondaryContainer);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
