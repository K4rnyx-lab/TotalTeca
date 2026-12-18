// Ordenar al revés invierte todo, como el Explorador de Windows (decidido por el usuario el 18/12/2026):
// en orden normal, carpetas (o grupos) primero; al revés, primero los archivos (o unidades) de la Z a la A y al
// final las carpetas (o grupos), también de la Z a la A.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  /// Los textos dados, de arriba abajo según su posición en la lista de la derecha.
  List<String> enOrden(WidgetTester tester, List<String> textos) {
    final y = {for (final t in textos) t: tester.getTopLeft(find.text(t).last).dy};
    return [...textos]..sort((a, b) => y[a]!.compareTo(y[b]!));
  }

  testWidgets('Al revés: archivos y unidades primero, carpetas y grupos al final', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_orden_reves_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    Directory(p.join(datos.path, 'Carpeta A')).createSync();
    Directory(p.join(datos.path, 'Carpeta Z')).createSync();
    File(p.join(datos.path, 'archivo b.txt')).writeAsStringSync('b');
    File(p.join(datos.path, 'archivo y.txt')).writeAsStringSync('y');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    late int g;
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      final c = e.sesion.catalogo!;
      g = c.crearGrupo('Principal');
      c.crearGrupo('Sub A', padre: g);
      c.crearGrupo('Sub Z', padre: g);
      await c.anadirUnidad(datos.path, nombre: 'Unidad B', grupo: g);
      await c.anadirUnidad(datos.path, nombre: 'Unidad Y', grupo: g);
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();

    // Archivos y carpetas de una unidad.
    e.ajustes
      ..ordenArchivos = 'nombre'
      ..ordenAscendente = true;
    e.irA(e.sesion.unidades.first.id, null);
    await tester.pumpAndSettle();
    const contenido = ['Carpeta A', 'Carpeta Z', 'archivo b.txt', 'archivo y.txt'];
    expect(enOrden(tester, contenido), contenido);
    e.ajustes.ordenAscendente = false;
    e.irA(e.sesion.unidades.first.id, null);
    await tester.pumpAndSettle();
    expect(enOrden(tester, contenido), ['archivo y.txt', 'archivo b.txt', 'Carpeta Z', 'Carpeta A']);

    // Subgrupos y unidades de un grupo: el segundo clic en «Nombre» lo pone al revés.
    e.desplegarHasta(e.rutaGrupo(g));
    e.seleccionar(NodoGrupo(g));
    await tester.pumpAndSettle();
    const grupo = ['Sub A', 'Sub Z', 'Unidad B', 'Unidad Y'];
    expect(enOrden(tester, grupo), grupo);
    final titulo = find.text('Nombre').last;
    await tester.tap(titulo);
    await tester.pumpAndSettle();
    if (enOrden(tester, grupo).first == 'Sub A') {
      // El primer clic solo eligió la columna (ya era «Nombre» de la A a la Z en otro modo): otro más.
      await tester.tap(titulo);
      await tester.pumpAndSettle();
    }
    expect(enOrden(tester, grupo), ['Unidad Y', 'Unidad B', 'Sub Z', 'Sub A']);
  });
}
