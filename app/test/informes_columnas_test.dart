// Lista para marcar qué entra en un informe: los grupos muestran su tamaño, unidades y fecha; el botón derecho
// en la cabecera elige columnas y el menú de marcar/plegar solo sale en las filas o el hueco.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/util/formato.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Informes: totales de grupo y columnas a elegir', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_inf_cols_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = Directory(p.join(dir.path, 'a'))..createSync();
    File(p.join(a.path, 'uno.txt')).writeAsStringSync('x' * 1000);
    final b = Directory(p.join(dir.path, 'b'))..createSync();
    File(p.join(b.path, 'dos.txt')).writeAsStringSync('y' * 2000);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    final c = e.catalogo!;
    final g = c.crearGrupo('Fotos');
    await tester.runAsync(() => c.anadirUnidad(a.path, nombre: 'Disco A', grupo: g));
    await tester.runAsync(() => c.anadirUnidad(b.path, nombre: 'Disco B', grupo: g));
    e.recargar();
    e.cambiarModulo(Modulo.informes);
    await tester.pumpAndSettle();

    // Fila del grupo con su tamaño (suma de las dos unidades) y «2» unidades.
    final fila = find.ancestor(of: find.text('Grupo: Fotos'), matching: find.byType(InkWell)).first;
    final total = e.unidades.fold<int>(0, (t, u) => t + u.usado);
    expect(total, greaterThan(0));
    expect(find.descendant(of: fila, matching: find.text(tamanoLegible(total))), findsOneWidget);
    expect(find.descendant(of: fila, matching: find.text('2')), findsOneWidget);

    // Botón derecho en la cabecera (también en su hueco): menú de columnas, no el de marcar.
    final cabecera = find.text('Nombre').last;
    final y = tester.getCenter(cabecera).dy;
    await tester.tapAt(Offset(1300, y), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Marcar todo'), findsNothing);
    expect(find.text('Añadido'), findsOneWidget);
    await tester.tap(find.text('Añadido'));
    await tester.pumpAndSettle();
    expect(e.ajustes.columnasMarcas, contains('creado'));
    // El menú sigue abierto (se pueden marcar varias) y la columna ya se ve detrás.
    expect(find.text('Añadido'), findsNWidgets(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Añadido'), findsOneWidget); // ahora es una columna

    // En el hueco bajo las filas: el menú de marcar y plegar.
    final ultima = tester.getBottomLeft(find.text('Unidad: Disco B').first);
    await tester.tapAt(ultima + const Offset(0, 60), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Marcar todo'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });
}
