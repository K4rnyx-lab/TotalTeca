// Inicio en una pantalla estrecha y alta (móvil o tableta en vertical): en la APK de prueba 1 salía un recuadro
// gris (error al dibujar la tarjeta «Consulta rápida», que no tenía límite de alto).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);
  for (final tam in const [Size(412, 860), Size(800, 1220)]) {
    testWidgets('Inicio en vertical $tam', (tester) async {
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final a = Ajustes.enMemoria()..abrirUltimos = false;
      await tester.pumpWidget(TotalTecaApp(estado: EstadoApp(a)));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
