// Lista de un grupo: menú de columnas en la cabecera (punto 25) que no se cierra al marcar (punto 26).
import 'dart:io';

import 'package:flutter/foundation.dart';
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

  testWidgets('Columnas de la lista de un grupo', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_col_grupo_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = Directory(p.join(dir.path, 'a'))..createSync();
    File(p.join(a.path, 'uno.txt')).writeAsStringSync('x' * 1000);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    final c = e.catalogo!;
    final g = c.crearGrupo('Fotos');
    await tester.runAsync(() => c.anadirUnidad(a.path, nombre: 'Disco A', grupo: g));
    e.recargar();
    e.seleccionar(NodoGrupo(g));
    await tester.pumpAndSettle();

    expect(find.text('Disco A'), findsWidgets);
    expect(find.text('Catalogada / cambio'), findsOneWidget);
    final y = tester.getCenter(find.text('Catalogada / cambio')).dy;
    await tester.tapAt(Offset(1350, y), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Sistema de archivos'), findsOneWidget);

    await tester.tap(find.text('Archivos').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sistema de archivos'));
    await tester.pumpAndSettle();
    // El menú sigue abierto tras marcar dos.
    expect(find.text('Restablecer columnas'), findsOneWidget);
    expect(e.ajustes.columnasUnidades, containsAll(['archivos', 'sistema']));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Restablecer columnas'), findsNothing);
    expect(find.text('Sistema de archivos'), findsOneWidget); // ahora es una columna

    // Ordenar por la columna nueva no da error.
    await tester.tap(find.text('Archivos').last);
    await tester.pumpAndSettle();
  });
}
