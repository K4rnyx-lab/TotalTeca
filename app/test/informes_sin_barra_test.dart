// Informes: con la ventana maximizada, el panel de opciones cabe entero, sin barra de desplazamiento
// (pedido por el usuario; los formatos van en una sola fila y la lista ocupa lo que queda).
// 1536×800 es una pantalla de 1920×1080 con el texto al 125 % de Windows.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  for (final tam in const [Size(1536, 800), Size(1920, 1040)]) {
    testWidgets('Informes sin barra a ${tam.width.toInt()}×${tam.height.toInt()}', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_inf_barra_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final a = Directory(p.join(dir.path, 'a'))..createSync();
      File(p.join(a.path, 'uno.txt')).writeAsStringSync('x');
      final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
      await tester.pumpWidget(TotalTecaApp(estado: e));
      await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
      e.conectadas.parar();
      await tester.runAsync(() => e.catalogo!.anadirUnidad(a.path, nombre: 'Disco A'));
      e.recargar();
      e.cambiarModulo(Modulo.informes);
      await tester.pumpAndSettle();
      for (final tipo in ['Informe por unidades', 'Lista de archivos', 'Espacio usado', 'Lo que elijas']) {
        final t = find.textContaining(tipo).first;
        await tester.tap(t);
        await tester.pumpAndSettle();
        final panel = find.ancestor(of: find.text('Formato'), matching: find.byType(Scrollable)).first;
        final pos = tester.state<ScrollableState>(panel).position;
        expect(pos.maxScrollExtent, 0, reason: '$tipo: el panel no cabe');
      }
    });
  }
}
