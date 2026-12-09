// Volver al catálogo con Esc y con el botón «Volver al catálogo».
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Esc y «Volver al catálogo» llevan al catálogo', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_volver_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    await tester.pump();
    expect(find.text('Volver al catálogo'), findsNothing);
    for (final m in [Modulo.buscar, Modulo.estadisticas, Modulo.informes]) {
      e.cambiarModulo(m);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(e.modulo, Modulo.catalogo, reason: '$m con Esc');
    }
    e.cambiarModulo(Modulo.duplicados);
    await tester.pump();
    await tester.tap(find.text('Volver al catálogo'));
    await tester.pump();
    expect(e.modulo, Modulo.catalogo);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
