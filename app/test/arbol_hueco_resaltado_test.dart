// Clic en el hueco del árbol (debajo de las filas): deja de verse resaltada la fila elegida (como en Windows);
// lo que se ve a la derecha no cambia. Un clic en una fila la vuelve a resaltar.
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Clic en el hueco del árbol quita el resaltado', (tester) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = tester.ensureSemantics();
    final dir = Directory.systemTemp.createTempSync('tt_hueco_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco');
    });
    e.conectadas.parar();
    e.recargar();
    e.verCatalogo();
    await tester.pumpAndSettle();

    final fila = find.descendant(of: find.bySemanticsLabel('Árbol del catálogo'), matching: find.text('Prueba'));
    // La fila resaltada tiene fondo de color (la no elegida, transparente).
    bool resaltada(String _) =>
        tester.widget<Material>(find.ancestor(of: fila.first, matching: find.byType(Material)).first).color !=
        Colors.transparent;
    // Al abrir, el catálogo ya es lo elegido.
    expect(resaltada('Prueba'), isTrue);

    // Hueco: muy abajo en el árbol, debajo de todas las filas.
    final arbol = tester.getRect(find.bySemanticsLabel('Árbol del catálogo').first);
    await tester.tapAt(Offset(arbol.left + 40, arbol.bottom - 10), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(resaltada('Prueba'), isFalse);
    expect(e.seleccion, isA<NodoRaiz>());

    // Un clic en la fila la vuelve a resaltar (sin ponerse a cambiar el nombre).
    await tester.tap(fila.first, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(resaltada('Prueba'), isTrue);
    expect(
      find.descendant(of: find.bySemanticsLabel('Árbol del catálogo'), matching: find.byType(TextField)),
      findsNothing,
    );
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    h.dispose();
  });
}
