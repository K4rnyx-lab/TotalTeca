// Menús del botón derecho compactos (pedido por el usuario el 18/12/2026): el de una unidad se ve entero de un
// vistazo, con «Propiedades» al final sin desplazar, «Eliminar unidad del catálogo…» en una sola línea y sin la
// opción de informe repetida.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/menus.dart';
import 'package:totalteca/pantallas/propiedades.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('el menú de una unidad cabe entero a 1536×800', (tester) async {
    tester.view.physicalSize = const Size(1536, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_menu_compacto_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('a');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'UNIDAD1');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();

    final u = e.sesion.unidades.first.id;
    // Abierto arriba del todo, como al pulsar en una de las primeras filas del árbol.
    menuNodo(tester.element(find.byType(Scaffold).first), e, NodoUnidad(u), const Offset(200, 120));
    await tester.pumpAndSettle();
    expect(find.text('Propiedades'), findsOneWidget);
    expect(find.text('Crear informe de esto…'), findsOneWidget);
    expect(find.text('Crear informe de esta unidad…'), findsNothing);
    // Todo a la vista: «Propiedades» dentro de la ventana y el menú sin desplazamiento.
    expect(tester.getBottomLeft(find.text('Propiedades')).dy, lessThan(800));
    final desplazable = find.ancestor(of: find.text('Propiedades'), matching: find.byType(Scrollable)).first;
    expect(tester.state<ScrollableState>(desplazable).position.maxScrollExtent, 0);
    // «Eliminar unidad del catálogo…» en una línea (tan alto como «Propiedades»).
    expect(
      tester.getSize(find.text('Eliminar unidad del catálogo…')).height,
      tester.getSize(find.text('Propiedades')).height,
    );
    await tester.tapAt(const Offset(1500, 780));
    await tester.pumpAndSettle();

    // Propiedades de la unidad: se ve todo sin desplazarse.
    mostrarPropiedadesNodo(tester.element(find.byType(Scaffold).first), e, NodoUnidad(u));
    await tester.pumpAndSettle();
    expect(find.text('Cerrar'), findsOneWidget);
    final zona = find
        .ancestor(
          of: find.descendant(of: find.byType(AlertDialog), matching: find.text('Usado')),
          matching: find.byType(Scrollable),
        )
        .first;
    expect(tester.state<ScrollableState>(zona).position.maxScrollExtent, 0);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });
}
