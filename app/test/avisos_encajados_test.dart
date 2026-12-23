// Avisos que deben verse enteros, sin barra, en un móvil en horizontal (A55: unos 891×411) siempre que se pueda
// (regla del usuario, 20/12/2026), y la ventana del idioma centrada aunque cambie el tamaño de la pantalla.
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:totalteca/pantallas/elegir_idioma.dart';
import 'package:totalteca/pantallas/rapida.dart';
import 'fuentes_prueba.dart';

Future<BuildContext> _montar(WidgetTester tester, Size tam, {double letra = 1}) async {
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      // Letra más grande y en negrita, como en el A55 del usuario.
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
  return ctx;
}

/// Ninguna barra de desplazamiento con algo que desplazar dentro de la ventana.
void _sinBarra(WidgetTester tester) {
  for (final e in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    expect(e.position.maxScrollExtent, 0, reason: 'la ventana necesita barra');
  }
}

void main() {
  setUpAll(cargarFuentesReales);
  final estado = EstadoApp(Ajustes.enMemoria());

  for (final (tam, letra) in const [
    (Size(891, 411), 1.0),
    (Size(891, 411), 1.15),
    (Size(411, 891), 1.15),
    (Size(1280, 720), 1.0),
  ]) {
    testWidgets('«Conserva tus catálogos originales» sin barra a $tam, letra $letra', (tester) async {
      final ctx = await _montar(tester, tam, letra: letra);
      avisoConservarOriginales(ctx, estado);
      await tester.pumpAndSettle();
      expect(find.text('Entendido'), findsOneWidget);
      _sinBarra(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('«Conserva tus catálogos originales» en el móvil no habla del botón derecho', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final ctx = await _montar(tester, const Size(411, 891));
    avisoConservarOriginales(ctx, estado);
    await tester.pumpAndSettle();
    expect(find.textContaining('mantenlo pulsado'), findsOneWidget);
    expect(find.textContaining('botón derecho'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('«Consulta rápida» se reduce en horizontal sin errores', (tester) async {
    final ctx = await _montar(tester, const Size(891, 411));
    consultaRapida(ctx, estado);
    await tester.pumpAndSettle();
    expect(find.text('Cancelar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('El idioma vuelve al centro al cambiar el tamaño de la pantalla', (tester) async {
    final ctx = await _montar(tester, const Size(891, 411));
    elegirIdioma(ctx, estado, primeraVez: true);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(411, 891);
    await tester.pumpAndSettle();
    await tester.pump();
    final r = tester.getRect(find.byKey(const ValueKey('elegir-idioma')));
    expect((r.center.dx - 411 / 2).abs(), lessThan(2));
    expect(find.byType(DialogoMovible), findsOneWidget);
  });
}
