// Móvil en vertical (Android, 411×891): Informes y Préstamos sin palabras partidas ni nada fuera de la pantalla.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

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
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });
}
