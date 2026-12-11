// Inicio sin catálogos recientes: el cuadro de «Catálogos recientes» sigue en su sitio (vacío, con una
// explicación) y las unidades conectadas no cambian de tamaño ni de posición (pedido por el usuario el 11/12/2026).
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/panel_unidades.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  for (final tam in const [Size(1920, 1000), Size(1366, 728)]) {
    testWidgets('unidades conectadas en el mismo sitio con y sin recientes (${tam.width.toInt()})', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ajustes = Ajustes.enMemoria()..abrirUltimos = false;
      final e = EstadoApp(ajustes);
      await tester.pumpWidget(TotalTecaApp(estado: e));
      e.conectadas.lista = [
        for (var i = 0; i < 2; i++)
          UnidadConectada(
            '${String.fromCharCode(69 + i)}:\\',
            Volumen.desdeJson({
              'root': '${String.fromCharCode(69 + i)}:\\',
              'label': 'Unidad $i',
              'serial': 'ABCD-${1000 + i}',
              'media_type': 1 + 2 * i,
              'capacity': 64000000000,
              'free': 20000000000,
            }),
            null,
          ),
      ];
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      e.conectadas.notifyListeners();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Catálogos recientes'), findsOneWidget);
      expect(find.textContaining('Aún no hay catálogos recientes'), findsOneWidget);
      final sin = tester.getRect(find.byType(PanelUnidades));
      if (const bool.fromEnvironment('CAPTURAS')) {
        await expectLater(
          find.byType(TotalTecaApp),
          matchesGoldenFile('capturas/inicio_sin_recientes_${tam.width.toInt()}.png'),
        );
      }

      ajustes.recientes = ['C:\\Catálogos\\Música.tteca', 'C:\\Catálogos\\Películas.tteca'];
      e.verInicio();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Aún no hay catálogos recientes'), findsNothing);
      expect(tester.getRect(find.byType(PanelUnidades)), sin);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
