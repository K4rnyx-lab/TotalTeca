// Casillas al pasar el ratón (como «Casillas de elementos» del Explorador de Windows): sin pulsar
// «Seleccionar», la casilla sale en la fila bajo el ratón, en la elegida y en las marcadas.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Casillas al pasar el ratón por la lista', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_casillas_raton_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    final c = e.catalogo!;
    final g = c.crearGrupo('Fotos');
    for (final n in ['A', 'B', 'C']) {
      final d = Directory(p.join(dir.path, n))..createSync();
      File(p.join(d.path, 'uno.txt')).writeAsStringSync('x');
      await tester.runAsync(() => c.anadirUnidad(d.path, nombre: 'Disco $n', grupo: g));
    }
    e.recargar();
    e.seleccionar(NodoGrupo(g));
    await tester.pumpAndSettle();

    // La fila de la lista (a la derecha del árbol).
    Finder fila(String n) {
      final todos = find.text('Disco $n');
      var mejor = todos.first;
      for (final f in todos.evaluate()) {
        if (tester.getCenter(find.byWidget(f.widget)).dx > tester.getCenter(mejor).dx) mejor = find.byWidget(f.widget);
      }
      return mejor;
    }

    // La casilla que está a la altura de una fila (o ninguna).
    Finder casillaDe(String n) {
      final y = tester.getCenter(fila(n)).dy;
      final enFila = find.byWidgetPredicate((w) => w is Checkbox && !w.tristate).hitTestable().evaluate().where((el) {
        final box = el.renderObject as RenderBox;
        return (box.localToGlobal(box.size.center(Offset.zero)).dy - y).abs() < 6;
      });
      return enFila.isEmpty ? find.byKey(const Key('ninguna')) : find.byWidget(enFila.first.widget);
    }

    // Sin el ajuste: no hay casillas en la lista.
    expect(find.byWidgetPredicate((w) => w is Checkbox && !w.tristate), findsNothing);

    e.ajustes.casillasRaton = true;
    e.avisar();
    await tester.pumpAndSettle();
    // Con el ajuste, la casilla de «todas» en la cabecera, pero ninguna en las filas hasta pasar el ratón.
    expect(find.byWidgetPredicate((w) => w is Checkbox && w.tristate), findsOneWidget);
    expect(casillaDe('B'), findsNothing);

    final raton = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await raton.addPointer(location: Offset.zero);
    addTearDown(raton.removePointer);
    await raton.moveTo(tester.getCenter(fila('B')));
    await tester.pumpAndSettle();
    expect(casillaDe('B'), findsOneWidget);
    expect(casillaDe('C'), findsNothing);

    // Clic normal en «Disco A»: queda marcada (con esta opción el clic suma) y su casilla se ve.
    await tester.tap(fila('A'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 400));
    await raton.moveTo(tester.getCenter(fila('B')));
    await tester.pumpAndSettle();
    expect(casillaDe('A'), findsOneWidget);
    expect(e.marcados.length, 1);
    // Marcar la casilla de «Disco B»: quedan las dos.
    await tester.tap(casillaDe('B'), kind: PointerDeviceKind.mouse);
    // La fila admite doble clic: el clic se resuelve pasado el tiempo del doble clic.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(e.marcados.length, 2);
    // Al quitar el ratón, las casillas de las marcadas siguen a la vista; la de C, no.
    await raton.moveTo(const Offset(5, 790));
    await tester.pumpAndSettle();
    expect(casillaDe('A'), findsOneWidget);
    expect(casillaDe('B'), findsOneWidget);
    expect(casillaDe('C'), findsNothing);

    // Clic en el NOMBRE de «Disco C»: también suma, no desmarca las otras (pedido por el usuario).
    await tester.tap(fila('C'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(e.marcados.length, 3);
    // Otro clic en «Disco A» la quita.
    await tester.tap(fila('A'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(e.marcados.length, 2);
    final casillaA = tester.widget<Checkbox>(casillaDe('A'));
    expect(casillaA.value, isFalse); // se sigue viendo (es la elegida), pero sin marcar

    // Esc quita todas las marcas.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.marcados, isEmpty);
    // Después, un clic en «Disco B» marca solo esa (antes se sumaba también «Disco A», la última pulsada).
    await tester.tap(fila('B'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(e.marcados.length, 1);
  });
}
