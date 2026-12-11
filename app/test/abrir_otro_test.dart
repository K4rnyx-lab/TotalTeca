// Al abrir otro catálogo con alguno abierto: «Abrirlo junto a los abiertos» o «Cerrar los abiertos y abrir solo este».
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/acciones.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Abrir otro catálogo: añadir o abrir solo ese', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_otro_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final rutas = [
      for (final n in ['Uno', 'Dos', 'Tres']) p.join(dir.path, '$n.tteca'),
    ];
    await tester.runAsync(() async {
      final e0 = EstadoApp(Ajustes.enMemoria());
      for (final r in rutas) {
        await e0.abrir(r);
        await e0.catalogo!.guardar();
      }
      e0.cerrarTodos();
    });
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(rutas[0]));
    e.conectadas.parar();
    await tester.pump();
    final ctx = tester.element(find.byType(Scaffold).first);

    Future<void> abrir(String ruta, String boton) async {
      var hecho = false;
      abrirCatalogo(ctx, e, ruta).then((_) => hecho = true);
      await tester.pumpAndSettle();
      expect(find.text('Ya hay catálogos abiertos'), findsOneWidget);
      await tester.tap(find.text(boton));
      for (var i = 0; i < 100 && !hecho; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(hecho, isTrue);
    }

    await abrir(rutas[1], 'Abrirlo junto a los abiertos');
    expect(e.sesiones, hasLength(2));
    await abrir(rutas[2], 'Cerrar los abiertos y abrir solo este');
    expect(e.sesiones, hasLength(1));
    expect(e.catalogo!.nombre, 'Tres');
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
