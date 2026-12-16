// Separadores que se arrastran (↔ ↕) y recuerdan el tamaño; arrastrar la barra de desplazamiento
// de la lista no hace el recuadro de selección.
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/divisor.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  test('limitarPanel respeta los mínimos', () {
    expect(limitarPanel(50, 1000, 200, 300), 200);
    expect(limitarPanel(900, 1000, 200, 300), 700);
    expect(limitarPanel(400, 1000, 200, 300), 400);
    expect(limitarPanel(400, 250, 200, 300), 100); // no cabe: en proporción
  });

  testWidgets('Separadores del catálogo y barra de la lista', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_paneles_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    for (var i = 0; i < 80; i++) {
      File(p.join(datos.path, 'archivo ${i.toString().padLeft(2, '0')}.txt')).writeAsStringSync('x');
    }
    final ajustes = Ajustes.enMemoria()..abrirUltimos = false;
    final e = EstadoApp(ajustes);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Datos');
    });
    e.conectadas.parar();
    e.recargar();
    e.verCatalogo();
    e.irA(e.unidades.first.id, null);
    await tester.pumpAndSettle();

    // ↔ entre el árbol y la lista: se arrastra y se recuerda. El doble clic no hace nada (pedido por el
    // usuario en la n257: la flecha de doble punta solo sirve para arrastrar).
    final divisores = find.byType(Divisor);
    expect(divisores, findsNWidgets(3));
    final vertical = find.byWidgetPredicate((w) => w is Divisor && w.horizontal);
    final x0 = tester.getCenter(vertical).dx;
    await tester.drag(vertical, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(vertical).dx, greaterThan(x0 + 150));
    expect(ajustes.paneles['catalogo_arbol'], greaterThan(450));
    await tester.tap(vertical);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(vertical);
    await tester.pumpAndSettle();
    expect(ajustes.paneles['catalogo_arbol'], greaterThan(450));
    expect(tester.getCenter(vertical).dx, greaterThan(x0 + 150));

    // ↕ de la ficha rápida: arrastrar hacia arriba la hace más alta.
    final ficha = find.byWidgetPredicate((w) => w is Divisor && !w.horizontal).last;
    final y0 = tester.getCenter(ficha).dy;
    await tester.drag(ficha, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(tester.getCenter(ficha).dy, lessThan(y0 - 80));
    expect(ajustes.paneles['catalogo_ficha'], isNotNull);

    // Arrastrar en la franja de la barra de desplazamiento de la lista: no marca nada.
    final lista = find.byType(ListView).at(1);
    final caja = tester.getRect(lista);
    final g = await tester.startGesture(Offset(caja.right - 5, caja.top + 20), kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, 30));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(e.marcados, isEmpty);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Clic en el hueco de la lista: no queda nada elegido', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_hueco_lista_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    for (final n in ['a.txt', 'b.txt']) {
      File(p.join(datos.path, n)).writeAsStringSync('x');
    }
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Datos');
    });
    e.conectadas.parar();
    e.recargar();
    e.verCatalogo();
    e.irA(e.unidades.first.id, null);
    await tester.pumpAndSettle();
    await tester.tap(find.text('a.txt'));
    await tester.pump(const Duration(milliseconds: 500)); // espera del doble clic
    await tester.pumpAndSettle();
    expect(e.entradaMarcada?.nombre, 'a.txt');
    final lista = tester.getRect(find.byType(ListView).at(1));
    await tester.tapAt(Offset(lista.center.dx, lista.bottom - 20), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(e.entradaMarcada, isNull);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
