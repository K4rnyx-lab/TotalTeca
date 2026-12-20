// Primer arranque en Android (móvil en horizontal): idioma, luego la visita guiada y luego «Conserva tus catálogos
// originales» (en la APK 3 del A55 no salió la visita, 20/12/2026).
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);
  testWidgets('primer arranque en Android: idioma, visita y aviso', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(891, 411);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = Ajustes.enMemoria()
      ..abrirUltimos = false
      ..tutorialVisto = false
      ..idiomaPorElegir = true
      ..avisoOriginales = true;
    final e = EstadoApp(a);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Aceptar'), findsOneWidget);
    await t.tap(find.text('Aceptar'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Paso 1 de 10'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
