// Columnas con el ratón de verdad (como en Windows): un temblor de un píxel y medio al hacer doble clic en la
// raya de un título no lo convierte en arrastre (antes el doble clic se perdía), al arrastrar la raya la
// columna sigue al ratón exactamente (antes se perdía lo movido al empezar) y un clic en el título del árbol
// lo ordena por esa columna.
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Columnas del árbol con el ratón: doble clic con temblor, arrastre exacto y ordenar', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_columnas_raton_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final grande = Directory(p.join(dir.path, 'grande'))..createSync();
    File(p.join(grande.path, 'b.bin')).writeAsBytesSync(List.filled(200000, 1));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    const largo = 'Colección de discos con un nombre muy largo que no cabe';
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      final g = e.sesion.catalogo!.crearGrupo(largo);
      final z = e.sesion.catalogo!.crearGrupo('Zz');
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'USBDISK', grupo: g);
      await e.sesion.catalogo!.anadirUnidad(grande.path, nombre: 'GRANDE', grupo: z);
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();

    final raton = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await raton.addPointer(location: Offset.zero);
    Future<void> clic(Offset o, {Offset temblor = Offset.zero}) async {
      await raton.moveTo(o);
      await raton.down(o);
      await tester.pump(const Duration(milliseconds: 30));
      await raton.moveTo(o + temblor);
      await raton.up();
      await tester.pump(const Duration(milliseconds: 60));
    }

    double y(Finder f) => tester.getTopLeft(f.first).dy;
    final zz = find.text('Zz'), col = find.text(largo);

    // Clic en «Tamaño»: «Zz» (la grande) sube; clic en «Nombre»: vuelve detrás.
    expect(y(zz), greaterThan(y(col)));
    await clic(tester.getCenter(find.text('Tamaño').first));
    await tester.pumpAndSettle();
    expect(e.ajustes.ordenArbol.name, 'tamano');
    expect(y(zz), lessThan(y(col)));
    await clic(tester.getCenter(find.text('Nombre').first));
    await tester.pumpAndSettle();
    expect(e.ajustes.ordenArbol.name, 'nombre');
    expect(y(zz), greaterThan(y(col)));

    // Arrastrar la raya de «Unidades» 100 px en 10 pasos: la columna crece 100 px.
    final unidades = find.ancestor(of: find.text('Unidades').first, matching: find.byType(SizedBox)).first;
    final antes = tester.getSize(unidades).width;
    final b = tester.getTopRight(unidades) + const Offset(-4, 13);
    await raton.moveTo(b);
    await raton.down(b);
    for (var i = 1; i <= 10; i++) {
      await raton.moveTo(b + Offset(10.0 * i, 0));
      await tester.pump();
    }
    await raton.up();
    await tester.pumpAndSettle();
    expect(tester.getSize(unidades).width - antes, closeTo(100, 0.5));

    // Doble clic con temblor en la raya de «Nombre»: se ajusta al nombre más largo.
    final nombre = find.ancestor(of: find.text('Nombre').first, matching: find.byType(SizedBox)).first;
    final bn = tester.getTopRight(nombre) + const Offset(-4, 13);
    await clic(bn, temblor: const Offset(1.5, 0.5));
    await clic(bn, temblor: const Offset(-1.5, 0));
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas['a.nombre'], greaterThan(350));
    expect(tester.takeException(), isNull);
    e.cerrarTodos();
    debugDefaultTargetPlatformOverride = null;
  });
}
