// La barra de herramientas va siempre en una línea: con poco ancho, primero los botones menos usados
// se quedan solo con el icono, luego todos; nunca pasa nada a una segunda línea.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';
import 'por_icono.dart';

void main() {
  setUpAll(cargarFuentesReales);

  for (final ancho in [1920.0, 1366.0, 1100.0, 1024.0, 800.0]) {
    testWidgets('Barra de herramientas en una línea a $ancho px', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = Size(ancho, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_barra_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
      await tester.pumpWidget(TotalTecaApp(estado: e));
      await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
      e.conectadas.parar();
      e.verCatalogo();
      await tester.pumpAndSettle();
      // Todos los botones en la misma línea (mismo centro vertical).
      final iconos = [Icons.note_add_outlined, Icons.save_outlined, Icons.undo, Icons.create_new_folder_outlined];
      final ys = {for (final i in iconos) tester.getCenter(porIcono(i).first).dy.round()};
      expect(ys, hasLength(1), reason: 'a $ancho px hay botones en otra línea');
      // Con mucho ancho, todos con su nombre.
      if (ancho >= 1366) expect(find.text('Nuevo grupo'), findsOneWidget);
      if (const bool.fromEnvironment('CAPTURAS')) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/barra_${ancho.round()}.png'));
      }
      e.cerrarTodos();
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
