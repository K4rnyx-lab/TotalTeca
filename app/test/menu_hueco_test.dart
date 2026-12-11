// Botón derecho en el hueco del árbol: menú general (y en una fila, el de la fila).
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Menú del hueco del árbol', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_hueco_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    e.verCatalogo();
    await tester.pumpAndSettle();
    final arbol = find.bySemanticsLabel('Árbol del catálogo');
    final abajo = tester.getBottomLeft(arbol) + const Offset(40, -20);
    await tester.tapAt(abajo, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Nuevo catálogo…'), findsOneWidget);
    expect(find.text('Guardar todos'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // En la fila del catálogo sale su propio menú.
    await tester.tap(find.text('Prueba').first, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Cerrar catálogo'), findsOneWidget);
    expect(find.text('Nuevo catálogo…'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // Con el menú de la fila abierto, otro botón derecho en la misma fila: no se abre otro encima.
    await tester.tap(find.text('Prueba').first, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('Prueba').first,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Nuevo catálogo…'), findsNothing, reason: 'se ha abierto el menú del hueco encima');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Con el botón derecho pulsado un rato sobre la fila: tampoco se abre el del hueco encima.
    final g = await tester.startGesture(
      tester.getCenter(find.text('Prueba').first),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('Cerrar catálogo'), findsOneWidget);
    expect(find.text('Nuevo catálogo…'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
