// La ventana «Añadir unidad o carpeta» se ve entera, sin barra de desplazamiento, en pantallas normales
// (dos columnas); en una ventana estrecha pasa a una columna que se puede desplazar.
// Necesita la biblioteca compilada: TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/acciones.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  for (final tam in const [Size(1366, 768), Size(1280, 720)]) {
    testWidgets('Añadir sin desplazamiento a ${tam.width.toInt()}×${tam.height.toInt()}', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('tt_anadir_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final a = Directory(p.join(dir.path, 'a'))..createSync();
      File(p.join(a.path, 'x.txt')).writeAsStringSync('x');
      final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
      await tester.pumpWidget(TotalTecaApp(estado: e));
      await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
      e.verCatalogo();
      await tester.pumpAndSettle();
      anadirUnidad(tester.element(find.byType(Scaffold).first), e, a.path);
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        if (find.text('Añadir unidad o carpeta').evaluate().isNotEmpty && i > 5) break;
      }
      await tester.pumpAndSettle();
      expect(find.text('Añadir unidad o carpeta'), findsOneWidget);
      if (const bool.fromEnvironment('CAPTURAS')) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/anadir_${tam.width.toInt()}.png'));
      }
      final desplaza = tester.state<ScrollableState>(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(Scrollable)).first,
      );
      expect(desplaza.position.maxScrollExtent, 0, reason: 'la ventana no debe necesitar desplazamiento');
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      e.cerrarTodos();
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('Añadir en el móvil en vertical: nombre del grupo nuevo entero y sin teclado', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_anadir_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = Directory(p.join(dir.path, 'a'))..createSync();
    File(p.join(a.path, 'x.txt')).writeAsStringSync('x');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.verCatalogo();
    await tester.pumpAndSettle();
    anadirUnidad(tester.element(find.byType(Scaffold).first), e, a.path);
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('Añadir unidad o carpeta').evaluate().isNotEmpty && i > 5) break;
    }
    await tester.pumpAndSettle();
    final etiqueta = find.text('Nombre del grupo nuevo');
    expect(etiqueta, findsOneWidget);
    final parrafo = tester.renderObject<RenderParagraph>(
      find.descendant(of: etiqueta, matching: find.byType(RichText)).first,
    );
    // A55 (APK 15): lado a lado con «Dentro de» salía «Nombre del grupo nu…».
    expect(parrafo.didExceedMaxLines, isFalse);
    expect(FocusManager.instance.primaryFocus?.context?.widget is EditableText, isFalse, reason: 'sale el teclado');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
