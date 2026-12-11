// Ficha rápida de una unidad por apartados: «Disco», «Lo catalogado» (con «Añadida el») y «Espacio del
// disco» con barra ocupado/libre; al pasar el ratón por un dato sale su explicación.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Ficha rápida por apartados', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_ficha_');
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
    final u = e.unidadesSinGrupo().first;
    e.seleccionar(NodoUnidad(u.id));
    await tester.pumpAndSettle();
    expect(find.text('Disco'), findsWidgets);
    expect(find.text('Lo catalogado'), findsOneWidget);
    expect(find.text('Añadida el'), findsOneWidget);
    expect(find.text('Qué se leyó'), findsOneWidget);
    if (u.capacidad > 0) {
      expect(find.text('Espacio del disco'), findsOneWidget);
      expect(find.textContaining('% ocupado'), findsOneWidget);
    }
    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/ficha.png'));
    }
    // Explicación al pasar el ratón.
    final raton = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await raton.addPointer(location: Offset.zero);
    addTearDown(raton.removePointer);
    await raton.moveTo(tester.getCenter(find.text('Añadida el')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Cuándo se añadió esta unidad al catálogo.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
