// Doble clic en el borde de «Nombre» del árbol con el nombre del catálogo como el más largo: tiene que caber
// entero, sin puntos suspensivos (prueba del usuario del 15/12/2026, punto 2).
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('el nombre del catálogo cabe entero tras ajustar la columna', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1920, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_ajuste_raiz_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    const nombre = 'COPIA PRUEBA Lista de discos 030325 - Mar25';
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, '$nombre.tteca'));
      e.sesion.catalogo!.crearGrupo('Archivo General');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();

    final tituloNombre = find.ancestor(of: find.text('Nombre').first, matching: find.byType(SizedBox)).first;
    final borde = tester.getTopRight(tituloNombre) + const Offset(-4, 13);
    await tester.tapAt(borde);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(borde);
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas['a.nombre'], isNotNull);
    for (final el in find.text(nombre).evaluate()) {
      final r = el.renderObject! as RenderParagraph;
      expect(r.didExceedMaxLines, isFalse, reason: 'el nombre del catálogo se corta (${r.size.width})');
    }
  });
}
