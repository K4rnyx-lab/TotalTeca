// Botón Atrás de Android (pedido por el usuario el 20/12/2026): hace lo que Esc; cuando Esc ya no hace nada, vuelve
// a Inicio y, en Inicio, sale preguntando por la sesión o los catálogos con cambios.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Atrás: subir, Inicio, preguntar y salir', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var salidas = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (llamada) async {
      if (llamada.method == 'SystemNavigator.pop') salidas++;
      return null;
    });
    final dir = Directory.systemTemp.createTempSync('tt_atras_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      final s = await e.abrirRapida();
      await s.catalogo!.anadirUnidad(dir.path, nombre: 'Disco');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesionRapida!);
    e.verCatalogo();
    await tester.pumpAndSettle();

    // Atrás, como Esc, va recogiendo el árbol; al final vuelve a Inicio.
    for (var i = 0; i < 10 && !e.enInicio; i++) {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    expect(e.enInicio, isTrue);
    expect(salidas, 0);

    // En Inicio, el primer Atrás solo avisa.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Pulsa Atrás otra vez para salir'), findsOneWidget);
    expect(find.text('¿Cerrar la sesión rápida?'), findsNothing);
    // Pasados 2 s vuelve a avisar en lugar de salir.
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2100)));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('¿Cerrar la sesión rápida?'), findsNothing);
    // El segundo seguido pregunta por la sesión rápida; con «Cancelar» no sale.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('¿Cerrar la sesión rápida?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(salidas, 0);
    expect(e.sesionRapida, isNotNull);
    e.cerrarTodos();
    e.verInicio();
    await tester.pumpAndSettle();

    // Sin nada pendiente: dos Atrás seguidos salen sin preguntar.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(salidas, 0);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(salidas, 1);
    debugDefaultTargetPlatformOverride = null;
  });
}
