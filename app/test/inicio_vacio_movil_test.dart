// Inicio recién instalado en el móvil (sin catálogos recientes), en vertical y en horizontal, con la letra normal y
// grande: el cuadro de Recientes enseña su explicación entera, sin barra de desplazamiento (en la APK 36 el texto largo
// no cabía y el cuadro vacío se desplazaba), y ningún texto se parte a media palabra.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';
import 'palabras_partidas.dart';

void main() {
  setUpAll(cargarFuentesReales);
  for (final tam in const [Size(411, 891), Size(891, 411), Size(360, 640)]) {
    for (final escala in [1.0, 1.3]) {
      testWidgets('Recientes vacío, ${tam.width.toInt()}×${tam.height.toInt()} letra $escala', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.physicalSize = tam;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final a = Ajustes.enMemoria()
          ..abrirUltimos = false
          ..escalaTexto = escala;
        await tester.pumpWidget(TotalTecaApp(estado: EstadoApp(a)));
        await tester.pump(const Duration(milliseconds: 400));
        final texto = find.textContaining('Aún no hay catálogos recientes');
        expect(texto, findsOneWidget);
        final lista = find.ancestor(of: texto, matching: find.byType(Scrollable)).first;
        final pos = tester.state<ScrollableState>(lista).position;
        expect(pos.maxScrollExtent, 0, reason: 'el cuadro vacío no debe desplazarse');
        expect(palabrasPartidas(tester), isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
