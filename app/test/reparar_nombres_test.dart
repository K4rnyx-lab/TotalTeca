// «Reparar nombres mal leídos» (aceptado por el usuario el 18/12/2026): vista previa con casillas, reparar lo
// elegido tras confirmar, y Deshacer lo deja como estaba.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/reparar_nombres.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('vista previa, elegir, reparar y deshacer', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_reparar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    // Nombres como los deja CD Bank al leer UTF-8 como Windows-1252.
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    final carpeta = Directory(p.join(datos.path, 'CanciÃ³n'))..createSync();
    File(p.join(carpeta.path, 'SÃ©nÃ©gal.mp3')).writeAsStringSync('x');
    File(p.join(carpeta.path, 'Bien escrito.mp3')).writeAsStringSync('x');
    File(p.join(datos.path, 'Pista â€“ 1.txt')).writeAsStringSync('x');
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

    final ctx = tester.element(find.byType(Scaffold).first);
    late Future<void> hecho;
    await tester.runAsync(() async {
      hecho = repararNombresMalLeidos(ctx, e);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Reparar nombres mal leídos'), findsOneWidget);
    expect(find.text('Sénégal.mp3'), findsOneWidget);
    expect(find.text('Canción'), findsOneWidget);
    expect(find.text('Pista – 1.txt'), findsOneWidget);
    expect(find.text('Bien escrito.mp3'), findsNothing);
    expect(find.text('Reparar 3 nombres…'), findsOneWidget);

    // Quitar la marca de la pista: se queda como está.
    await tester.tap(find.text('Pista – 1.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Reparar 2 nombres…'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reparar-elegidos')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('¿Reparar 2 nombres?'), findsOneWidget);
    await tester.tap(find.text('Reparar'));
    await tester.runAsync(() async {
      await hecho;
    });
    await tester.pumpAndSettle();

    final c = e.sesion.catalogo!;
    final nombres = await tester.runAsync(() async => (await c.reparacionesNombres()).map((r) => r.antes).toList());
    expect(nombres, ['Pista â€“ 1.txt'], reason: 'solo queda la que no se eligió');
    expect(find.textContaining('2 nombres reparados'), findsOneWidget);
    // El aviso se va solo, como los demás, aunque lleve el botón «Deshacer» (n266).
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);

    // Deshacer: vuelven los tres.
    await tester.runAsync(() => c.deshacer());
    final otra = await tester.runAsync(() async => (await c.reparacionesNombres()).length);
    expect(otra, 3);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });
}
