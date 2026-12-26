// «Consulta rápida» entera, sin barra de desplazamiento, en todas las formas de pantalla (pedido por el usuario el
// 26/12/2026: ya no se añaden más opciones después de la de juegos, así que todas tienen que verse a la vez).
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/pantallas/rapida.dart';
import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);
  final estado = EstadoApp(Ajustes.enMemoria());

  for (final ingles in [false, true]) {
    for (final (tam, letra, android) in const [
      (Size(411, 891), 1.0, true),
      (Size(411, 891), 1.15, true),
      (Size(891, 411), 1.0, true),
      (Size(891, 411), 1.15, true),
      (Size(800, 1280), 1.0, true),
      (Size(1280, 800), 1.0, true),
      (Size(800, 600), 1.0, false),
      (Size(1024, 600), 1.0, false),
      (Size(1366, 768), 1.0, false),
      (Size(1920, 1080), 1.3, false),
    ]) {
      testWidgets(
        'Consulta rápida entera a $tam, letra $letra${android ? ' (Android)' : ''}${ingles ? ' en inglés' : ''}',
        (tester) async {
          if (ingles) idiomaActual = Idioma.en;
          addTearDown(() => idiomaActual = Idioma.es);
          if (android) debugDefaultTargetPlatformOverride = TargetPlatform.android;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          tester.view.physicalSize = tam;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          late BuildContext ctx;
          await tester.pumpWidget(
            MaterialApp(
              builder: (c, h) => MediaQuery(
                data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra), boldText: letra > 1),
                child: h!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (c) {
                    ctx = c;
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          );
          consultaRapida(ctx, estado);
          await tester.pumpAndSettle();
          for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
            expect(s.position.maxScrollExtent, 0, reason: 'la ventana necesita barra');
          }
          final pantalla = Offset.zero & tam;
          for (final a in AccionRapida.values) {
            final f = find.text(a.titulo);
            expect(f, findsOneWidget, reason: a.titulo);
            final r = tester.getRect(f);
            expect(
              pantalla.contains(r.topLeft) && pantalla.contains(r.bottomRight),
              isTrue,
              reason: '${a.titulo} fuera',
            );
          }
          expect(find.text(tr('Cancelar')), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('CAPTURAS')) {
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                'capturas/consulta_rapida_${tam.width.toInt()}x${tam.height.toInt()}_$letra${ingles ? '_en' : ''}.png',
              ),
            );
          }
          debugDefaultTargetPlatformOverride = null;
        },
      );
    }
  }
}
