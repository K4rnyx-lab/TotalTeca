// Buscar en el móvil (A55 con la APK 38, 28/12/2026): al buscar se pliegan las opciones para que se vean los
// resultados, un toque en un resultado lleva al catálogo con lo encontrado a la vista, y mientras se baja de una
// nube el archivo elegido se ve su progreso.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/util/elegir_archivo.dart';

import 'fuentes_prueba.dart';

Future<void> _esperar(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump();
  }
  await t.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Buscar en el móvil: opciones plegadas al buscar y un toque lleva al catálogo', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    t.view.physicalSize = const Size(411, 891);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_buscar_movil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await t.pumpWidget(TotalTecaApp(estado: e));
    await t.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    final c = e.catalogo!;
    final peliculas = c.crearGrupo('Películas');
    final dvd = c.crearGrupo('DVD', padre: peliculas);
    for (var i = 0; i < 30; i++) {
      c.crearGrupo('Grupo ${i.toString().padLeft(2, '0')}');
    }
    final amelie = c.anadirObjeto('Amelie (2001)', 10, grupo: dvd);
    e.recargar();
    e
      ..enInicio = false
      ..cambiarModulo(Modulo.buscar);
    await _esperar(t);

    // Opciones abiertas: ocupan buena parte de la pantalla.
    await t.tap(find.text('Opciones de búsqueda'));
    await t.pumpAndSettle();
    expect(find.text('Dónde buscar'), findsOneWidget);

    await t.enterText(find.byKey(const ValueKey('barra-buscar')), 'amelie');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await _esperar(t);
    expect(e.resultados!.map((r) => r.nombre), ['Amelie (2001)']);
    // Se han plegado solas: se ven los resultados.
    expect(find.text('Dónde buscar'), findsNothing);
    expect(find.text('Amelie (2001)'), findsOneWidget);

    // Un solo toque (como dice el texto «Toca uno para verlo en el catálogo»).
    await t.tap(find.text('Amelie (2001)'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(e.modulo, Modulo.catalogo);
    expect(e.seleccion, isA<NodoUnidad>());
    expect((e.seleccion as NodoUnidad).id, amelie);
    expect(e.panelMovil.value, PanelMovil.arbol);
    // El árbol está desplegado hasta ella y la deja a la vista.
    expect(find.text('Amelie (2001)'), findsOneWidget);
    expect(t.getRect(find.text('Amelie (2001)')).bottom, lessThan(891));

    // Bajando un catálogo de Google Drive: el progreso se ve.
    copiaEnCurso.value = const CopiaEnCurso(
      nombre: 'Mi catálogo.tteca',
      hecho: 2000000,
      total: 4000000,
      nube: 'Google Drive',
    );
    await t.pump();
    expect(find.byKey(const ValueKey('progreso-copia')), findsOneWidget);
    expect(find.text('Bajando «Mi catálogo.tteca» de Google Drive…'), findsOneWidget);
    expect(find.text('50\u00a0%'), findsOneWidget);
    copiaEnCurso.value = null;
    await t.pump();
    expect(find.byKey(const ValueKey('progreso-copia')), findsNothing);

    e.cerrarTodos();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 16));
    debugDefaultTargetPlatformOverride = null;
  });
}
