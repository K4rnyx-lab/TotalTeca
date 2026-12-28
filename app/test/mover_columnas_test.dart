// Cambiar el orden de las columnas arrastrando sus títulos (Windows) o con «Cambiar el orden de las columnas…» del
// menú de los títulos (Android, también en Windows), y botones de marcar que no cambian de ancho al marcarlos
// (pedidos por el usuario el 28/12/2026).
import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/chip_marca.dart';
import 'package:totalteca/pantallas/mover_columna.dart';
import 'package:totalteca/pantallas/tabla.dart';

void main() {
  comprobarBotonesSinCambioDeAncho();
  test('moverEnLista y ordenSegun', () {
    expect(moverEnLista(['a', 'b', 'c'], 'c', 'a', antes: true), ['c', 'a', 'b']);
    expect(moverEnLista(['a', 'b', 'c'], 'a', 'c', antes: false), ['b', 'c', 'a']);
    expect(moverEnLista(['a', 'b', 'c'], 'a', 'a', antes: true), ['a', 'b', 'c']);
    expect(ordenSegun(['a', 'b', 'c'], null), ['a', 'b', 'c']);
    expect(ordenSegun(['a', 'b', 'c'], ['c', 'a', 'b']), ['c', 'a', 'b']);
    // Columna nueva (d) que no estaba en lo guardado: al final.
    expect(ordenSegun(['a', 'b', 'c', 'd'], ['c', 'a', 'b']), ['c', 'a', 'b', 'd']);
    expect(ordenSegun(['a', 'x', 'b'], ['b', 'a']), ['b', 'a', 'x']);
    // Columnas que ya no existen se olvidan.
    expect(ordenSegun(['a', 'b'], ['z', 'b', 'a']), ['b', 'a']);
  });

  Future<EstadoApp> poner(WidgetTester tester, TargetPlatform plataforma) async {
    debugDefaultTargetPlatformOverride = plataforma;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(900, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: plataforma),
        home: Scaffold(
          body: Tabla<int>(
            estado: e,
            prefijo: 'prueba',
            filas: List.generate(20, (i) => i),
            columnas: [
              ColumnaTabla<int>('n', 'Nombre', ancho: 200, texto: (i) => 'Fila $i'),
              ColumnaTabla<int>('t', 'Tamaño', ancho: 150, texto: (i) => '$i KB'),
              ColumnaTabla<int>('u', 'Ubicación', ancho: 200, texto: (i) => 'Carpeta $i'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return e;
  }

  double x(WidgetTester tester, String t) => tester.getTopLeft(find.text(t).first).dx;

  testWidgets('Windows: arrastrar el título «Ubicación» delante de «Tamaño»', (tester) async {
    final e = await poner(tester, TargetPlatform.windows);
    expect(x(tester, 'Tamaño') < x(tester, 'Ubicación'), isTrue);
    final desde = tester.getCenter(find.text('Ubicación'));
    final hasta = tester.getTopLeft(find.text('Tamaño')) + const Offset(4, 6);
    final g = await tester.startGesture(desde, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton);
    for (var i = 1; i <= 12; i++) {
      await g.moveTo(Offset.lerp(desde, hasta, i / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(e.ajustes.ordenColumnas['prueba'], ['n', 'u', 't']);
    expect(x(tester, 'Ubicación') < x(tester, 'Tamaño'), isTrue);
    // Las celdas siguen a su título.
    expect(x(tester, 'Carpeta 0') < x(tester, '0 KB'), isTrue);
  });

  testWidgets('«Nombre» se queda la primera: no se arrastra, nada va delante y no sale en «Orden de las columnas»', (
    tester,
  ) async {
    final e = await poner(tester, TargetPlatform.windows);
    Future<void> arrastrar(Offset desde, Offset hasta) async {
      final g = await tester.startGesture(desde, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton);
      for (var i = 1; i <= 12; i++) {
        await g.moveTo(Offset.lerp(desde, hasta, i / 12)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    await arrastrar(tester.getCenter(find.text('Nombre')), tester.getCenter(find.text('Ubicación')));
    expect(e.ajustes.ordenColumnas['prueba'], isNull);
    await arrastrar(
      tester.getCenter(find.text('Ubicación')),
      tester.getTopLeft(find.text('Nombre')) + const Offset(4, 6),
    );
    expect(e.ajustes.ordenColumnas['prueba'], ['n', 'u', 't']);
    expect(x(tester, 'Nombre') < x(tester, 'Ubicación'), isTrue);
  });

  testWidgets('Android: mantener pulsado el título → «Cambiar el orden de las columnas…»', (tester) async {
    final e = await poner(tester, TargetPlatform.android);
    await tester.longPress(find.text('Tamaño'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambiar el orden de las columnas…'));
    await tester.pumpAndSettle();
    expect(find.text('Orden de las columnas'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bajar-t')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ordenar-columnas-aceptar')));
    await tester.pumpAndSettle();
    expect(e.ajustes.ordenColumnas['prueba'], ['n', 'u', 't']);
    expect(x(tester, 'Ubicación') < x(tester, 'Tamaño'), isTrue);
    // Arrastrar con el dedo un título no lo mueve (desplaza la lista).
    await tester.drag(find.text('Ubicación'), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(e.ajustes.ordenColumnas['prueba'], ['n', 'u', 't']);
  });

  testWidgets('Android: mantener pulsado el título y llevarlo con el dedo lo cambia de sitio', (tester) async {
    final e = await poner(tester, TargetPlatform.android);
    final desde = tester.getCenter(find.text('Ubicación'));
    final hasta = tester.getTopLeft(find.text('Tamaño')) + const Offset(4, 6);
    final g = await tester.startGesture(desde);
    await tester.pump(MoverColumna.esperaTactil + const Duration(milliseconds: 50));
    for (var i = 1; i <= 12; i++) {
      await g.moveTo(Offset.lerp(desde, hasta, i / 12)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(e.ajustes.ordenColumnas['prueba'], ['n', 'u', 't']);
    expect(x(tester, 'Ubicación') < x(tester, 'Tamaño'), isTrue);
    expect(find.text('Cambiar el orden de las columnas…'), findsNothing);
    // Mantenerlo pulsado y soltarlo sin moverlo abre el menú de columnas.
    final g2 = await tester.startGesture(tester.getCenter(find.text('Tamaño')));
    await tester.pump(const Duration(milliseconds: 700));
    await g2.up();
    await tester.pumpAndSettle();
    expect(find.text('Cambiar el orden de las columnas…'), findsOneWidget);
  });

  for (final plataforma in [TargetPlatform.windows, TargetPlatform.android]) {
    testWidgets('ChipMarca no cambia de ancho al marcarlo (${plataforma.name})', (tester) async {
      debugDefaultTargetPlatformOverride = plataforma;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      var marcado = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: plataforma),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, set) => ChipMarca(
                  label: const Text('Documentos'),
                  selected: marcado,
                  onSelected: (v) => set(() => marcado = v),
                ),
              ),
            ),
          ),
        ),
      );
      final antes = tester.getSize(find.byType(ChipMarca));
      await tester.tap(find.byType(ChipMarca));
      await tester.pumpAndSettle();
      expect(marcado, isTrue);
      expect(tester.getSize(find.byType(ChipMarca)), antes);
    });
  }
}

/// Ningún botón de marcar o elegir del programa cambia de ancho al marcarlo (pedido por el usuario el 28/12/2026:
/// «revisa que no pase con otros botones»): los FilterChip/ChoiceChip van sin la ✓ (o son ChipMarca) y los
/// SegmentedButton sin el icono de elegido.
void comprobarBotonesSinCambioDeAncho() {
  test('botones de marcar sin cambio de ancho en todo el programa', () {
    final malos = <String>[];
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.endsWith('chip_marca.dart')) continue;
      final s = f.readAsStringSync();
      for (final (clase, propiedad) in [
        ('FilterChip(', 'showCheckmark: false'),
        ('ChoiceChip(', 'showCheckmark: false'),
        ('SegmentedButton<', 'showSelectedIcon: false'),
      ]) {
        var i = 0;
        while ((i = s.indexOf(clase, i)) >= 0) {
          final trozo = s.substring(i, (i + 1400).clamp(0, s.length));
          if (!trozo.contains(propiedad)) malos.add('${f.path}: $clase en ${s.substring(0, i).split('\n').length}');
          i += clase.length;
        }
      }
    }
    expect(malos, isEmpty);
  });
}
