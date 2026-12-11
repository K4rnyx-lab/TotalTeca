// «Juntar» dos unidades: desde el botón derecho («Juntar con otra unidad…») y al soltar una unidad
// en otro catálogo donde ya hay una con ese nombre («Juntar con la existente»).
// Necesita la biblioteca compilada: TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/arrastrar.dart';
import 'package:totalteca/pantallas/juntar.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  late Directory dir;
  late String a, b;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('tt_juntar_');
    a = p.join(dir.path, 'a');
    b = p.join(dir.path, 'b');
    Directory(p.join(a, 'Fotos')).createSync(recursive: true);
    File(p.join(a, 'Fotos', 'playa.jpg')).writeAsStringSync('x' * 50);
    Directory(p.join(b, 'Fotos')).createSync(recursive: true);
    File(p.join(b, 'Fotos', 'sol.jpg')).writeAsStringSync('x' * 70);
    File(p.join(b, 'musica.mp3')).writeAsStringSync('x' * 100);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> esperar(WidgetTester tester, EstadoApp e) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (e.tarea == null && i > 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<EstadoApp> preparar(WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    return e;
  }

  testWidgets('«Juntar con otra unidad…» dentro de una carpeta', (tester) async {
    final e = await preparar(tester);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    final c = e.catalogo!;
    await tester.runAsync(() => c.anadirUnidad(a, nombre: 'Viejo'));
    final ub = (await tester.runAsync(() => c.anadirUnidad(b, nombre: 'Nuevo')))!;
    e.recargar();
    e.verCatalogo();
    await tester.pumpAndSettle();

    final viejo = e.unidades.firstWhere((u) => u.nombre == 'Viejo');
    juntarConOtra(tester.element(find.byType(Scaffold).first), e, viejo);
    await tester.pumpAndSettle();
    final dialogo = find.byType(AlertDialog);
    await tester.tap(find.descendant(of: dialogo, matching: find.text('Sin grupo')));
    await tester.pumpAndSettle();
    // Solo «Nuevo» se despliega (la de origen no se puede elegir ni desplegar).
    await tester.tap(find.descendant(of: dialogo, matching: find.byTooltip('Desplegar')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: dialogo, matching: find.text('Fotos')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: dialogo, matching: find.text('Prueba › Sin grupo › Nuevo › Fotos')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Juntar en «Fotos»'));
    await esperar(tester, e);

    // «Viejo/Fotos/playa.jpg» queda en «Nuevo/Fotos/Fotos/playa.jpg».
    expect(e.unidades.map((u) => u.nombre), ['Nuevo']);
    final fotos = c.contenido(ub, null).firstWhere((x) => x.nombre == 'Fotos');
    final dentro = c.contenido(ub, fotos.id).firstWhere((x) => x.nombre == 'Fotos');
    expect(c.contenido(ub, dentro.id).map((x) => x.nombre), ['playa.jpg']);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Botón derecho: «Juntar con otra unidad…»', (tester) async {
    final e = await preparar(tester);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    final c = e.catalogo!;
    await tester.runAsync(() => c.anadirUnidad(a, nombre: 'Viejo'));
    final ub = (await tester.runAsync(() => c.anadirUnidad(b, nombre: 'Nuevo')))!;
    e.recargar();
    e.verCatalogo();
    await tester.pumpAndSettle();

    final viejo = e.unidades.firstWhere((u) => u.nombre == 'Viejo');
    juntarConOtra(tester.element(find.byType(Scaffold).first), e, viejo);
    await tester.pumpAndSettle();
    expect(find.text('Juntar «Viejo» con otra unidad'), findsOneWidget);
    // Árbol: el catálogo desplegado; «Sin grupo» se despliega al pulsarlo.
    final dialogo = find.byType(AlertDialog);
    await tester.tap(find.descendant(of: dialogo, matching: find.text('Sin grupo')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: dialogo, matching: find.text('la que se junta')), findsOneWidget);
    await tester.tap(find.descendant(of: dialogo, matching: find.text('Nuevo')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: dialogo, matching: find.text('Prueba › Sin grupo › Nuevo')), findsOneWidget);
    if (const bool.fromEnvironment('CAPTURAS')) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/juntar.png'));
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Juntar en «Nuevo»'));
    await esperar(tester, e);

    // Queda solo «Nuevo», con lo de las dos; «Fotos» es una sola carpeta.
    expect(e.unidades.map((u) => u.nombre), ['Nuevo']);
    final fotos = c.contenido(ub, null).where((x) => x.nombre == 'Fotos').toList();
    expect(fotos, hasLength(1));
    expect(c.contenido(ub, fotos.single.id).map((x) => x.nombre).toSet(), {'playa.jpg', 'sol.jpg'});
    expect(e.unidad(ub)!.usado, 220);
    expect(find.textContaining('Juntada «Viejo» en «Nuevo»: 1 archivo añadido'), findsOneWidget);

    // Ctrl+Z (deshacer) lo deja todo como estaba, de una vez.
    await tester.runAsync(() => c.deshacer());
    e.recargar();
    expect(e.unidades.map((u) => u.nombre).toSet(), {'Viejo', 'Nuevo'});
    expect(c.contenido(ub, fotos.single.id).map((x) => x.nombre), ['sol.jpg']);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Soltar en otro catálogo donde ya está: «Juntar con la existente»', (tester) async {
    final e = await preparar(tester);
    late SesionCatalogo uno, dos;
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      uno = e.sesion;
      await uno.catalogo!.anadirUnidad(a, nombre: 'KINGSTON');
      await e.abrir(p.join(dir.path, 'Dos.tteca'));
      dos = e.sesion;
      await dos.catalogo!.anadirUnidad(b, nombre: 'KINGSTON');
    });
    e.conectadas.parar();
    e.recargarSesion(uno);
    e.recargarSesion(dos);
    e.verCatalogo();
    await tester.pumpAndSettle();
    final u1 = uno.unidades.single;
    final u2 = dos.unidades.single;

    soltar(
      tester.element(find.byType(Scaffold).first),
      e,
      Arrastre(uno, NodoUnidad(u1.id), null, 'KINGSTON'),
      dos,
      NodoSinGrupo(),
      null,
      Zona.dentro,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Copiar'));
    await tester.pumpAndSettle();
    expect(find.text('Ya hay una unidad con ese nombre'), findsOneWidget);
    expect(find.text('Cambiar el nombre a «KINGSTON (2)»'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Juntar con la existente'));
    await esperar(tester, e);

    expect(dos.unidades.map((u) => u.nombre), ['KINGSTON']);
    final fotos = dos.catalogo!.contenido(u2.id, null).firstWhere((x) => x.nombre == 'Fotos');
    expect(dos.catalogo!.contenido(u2.id, fotos.id).map((x) => x.nombre).toSet(), {'playa.jpg', 'sol.jpg'});
    expect(uno.unidades, hasLength(1)); // copiar: el de origen no cambia
    expect(find.textContaining('Juntado en «KINGSTON»: 1 archivo añadido'), findsOneWidget);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
