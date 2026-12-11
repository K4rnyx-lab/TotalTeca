// La flecha ▾ de Buscar despliega todas las búsquedas recientes, aunque ya esté escrita una de ellas
// (antes la lista salía vacía y la flecha parecía no hacer nada).
import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Buscar: la flecha ▾ muestra todas las búsquedas recientes', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_flecha_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    e.ajustes.busquedas = ['PROYECTOS', 'beatles', 'fotos'];
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    e.cambiarModulo(Modulo.buscar);
    await tester.pumpAndSettle();
    final campo = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Buscar');
    expect(campo, findsOneWidget);
    await tester.enterText(campo, 'PROYECTOS');
    await tester.pumpAndSettle();
    // Escrita la misma búsqueda, no hay sugerencias.
    expect(find.textContaining('Búsquedas recientes'), findsNothing);
    await tester.tap(find.byTooltip('Últimas búsquedas'));
    await tester.pumpAndSettle();
    expect(find.text('Búsquedas recientes (3)'), findsOneWidget);
    expect(find.text('beatles'), findsOneWidget);
    // Otra vez la flecha: se cierra.
    await tester.tap(find.byTooltip('Últimas búsquedas'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Búsquedas recientes'), findsNothing);
    // Y Esc también la cierra sin borrar lo escrito.
    await tester.tap(find.byTooltip('Últimas búsquedas'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.textContaining('Búsquedas recientes'), findsNothing);
    expect(find.text('PROYECTOS'), findsWidgets);
  });
}
