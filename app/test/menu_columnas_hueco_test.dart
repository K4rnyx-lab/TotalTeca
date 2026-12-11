// Botón derecho en el hueco vacío de la cabecera de la lista (a la derecha de las columnas): también sale el
// menú para elegir columnas (antes solo salía sobre los títulos).
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Menú de columnas en el hueco de la cabecera', (tester) async {
    tester.view.physicalSize = const Size(1600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_columnas_');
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
    e.seleccionar(NodoUnidad(e.unidadesSinGrupo().first.id));
    await tester.pumpAndSettle();

    final nombre = find.text('Nombre').last;
    final y = tester.getCenter(nombre).dy;
    // Muy a la derecha de la ventana, en la misma altura que los títulos: no hay ninguna columna.
    await tester.tapAt(Offset(1560, y), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Multimedia'), findsOneWidget);
    expect(find.textContaining('Ocultar'), findsNothing);
  });
}
