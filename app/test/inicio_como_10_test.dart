// Inicio conserva la distribución de la 1.0 (decisión del usuario, 13/12/2026): la tarjeta «Consulta rápida» se
// añade a la derecha sin mover nada. Las medidas son las de la versión 1.0 (etiqueta v1.0.0) con estas mismas
// ventanas y tamaños de letra; si cambia un solo píxel, la prueba falla.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);
  final medidas10 = {
    (1920.0, 1040.0, 1.0): 639.5,
    (1920.0, 1040.0, 1.3): 646.5,
    (1366.0, 768.0, 1.0): 477.5,
    (1366.0, 768.0, 1.3): 483.0,
    (1024.0, 700.0, 1.0): 384.5,
    (1024.0, 700.0, 1.3): 446.0,
    (800.0, 600.0, 1.0): 430.0,
    (800.0, 600.0, 1.3): 497.0,
  };
  for (final MapEntry(key: (ancho, alto, escala), value: arriba) in medidas10.entries) {
    testWidgets('Inicio como en la 1.0 a ${ancho.toInt()}×${alto.toInt()}, letra $escala', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = Size(ancho, alto);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final e = EstadoApp(
        Ajustes.enMemoria()
          ..abrirUltimos = false
          ..escalaTexto = escala,
      );
      await tester.pumpWidget(TotalTecaApp(estado: e));
      e.conectadas.parar();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Consulta rápida'), findsOneWidget);
      expect(tester.getRect(find.text('Catálogos recientes').first).top, arriba);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
