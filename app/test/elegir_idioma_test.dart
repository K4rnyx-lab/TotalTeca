// Idioma: en el primer arranque sale la ventana para elegirlo (con el de Windows marcado) y, al elegir
// English, todo el programa cambia al momento; desde Inicio se vuelve al castellano.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/idioma/idioma.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => idiomaActual = Idioma.es);

  testWidgets('Primer arranque: elegir English y volver al castellano desde Inicio', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = Ajustes.enMemoria()
      ..abrirUltimos = false
      ..avisoOriginales = false
      ..idiomaPorElegir = true
      ..idioma = Idioma.es;
    final e = EstadoApp(a);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.pumpAndSettle();
    // La ventana sale sola, en los dos idiomas, sin «Cancelar».
    expect(find.byKey(const ValueKey('elegir-idioma')), findsOneWidget);
    expect(find.text('Idioma · Language'), findsOneWidget);
    expect(find.text('Cancelar'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('idioma-en')));
    await tester.pump();
    expect(find.text('OK'), findsOneWidget); // los botones cambian con lo marcado
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(idiomaActual, Idioma.en);
    expect(a.idioma, Idioma.en);
    expect(a.idiomaPorElegir, isFalse);
    expect(find.text('New catalog'), findsWidgets);
    expect(find.text('Nuevo catálogo'), findsNothing);
    // Desde Inicio, de vuelta al castellano.
    await tester.tap(find.byKey(const ValueKey('boton-idioma')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('idioma-es')));
    await tester.pump();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(idiomaActual, Idioma.es);
    expect(find.text('Nuevo catálogo'), findsWidgets);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
