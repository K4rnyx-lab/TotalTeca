// Columnas del árbol («Nombre» y las elegidas con el botón derecho: Tamaño, Unidades, Fecha…): se estrechan o ensanchan arrastrando el borde del título,
// con doble clic en el borde se ajustan a lo escrito, el ancho se recuerda y, si no caben,
// sale abajo una barra para desplazarse a los lados.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Columnas del árbol: arrastrar, doble clic y barra a los lados', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_columnas_arbol_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    const largo = 'Colección de discos con un nombre muy largo que no cabe en el panel';
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      final g = e.sesion.catalogo!.crearGrupo(largo);
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'USBDISK', grupo: g);
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    e.desplegarHasta(e.rutaUnidad(e.sesion.unidades.first.id));
    await tester.pumpAndSettle();

    expect(find.text('Nombre'), findsWidgets);
    expect(find.text('Fecha'), findsNothing);
    final titulo = find.ancestor(of: find.text('Unidades').first, matching: find.byType(SizedBox)).first;
    final anchoAntes = tester.getSize(titulo).width;

    // Arrastrar el borde derecho de «Unidades» lo ensancha y se recuerda.
    final borde = tester.getTopRight(titulo) + const Offset(-4, 13);
    await tester.dragFrom(borde, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas['a.unidades'], greaterThan(anchoAntes + 30));

    // Doble clic en el borde de «Nombre»: el ancho justo para el nombre más largo, que ya no cabe en el
    // panel y deja ver la barra de abajo para desplazarse a los lados.
    final tituloNombre = find.ancestor(of: find.text('Nombre').first, matching: find.byType(SizedBox)).first;
    final bordeNombre = tester.getTopRight(tituloNombre) + const Offset(-4, 13);
    await tester.tapAt(bordeNombre);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(bordeNombre);
    await tester.pumpAndSettle();
    final ajustado = e.ajustes.anchosColumnas['a.nombre']!;
    // Lo que mide el nombre escrito (con su sangría e icono por delante, menos de 120 px).
    final texto = (TextPainter(
      text: TextSpan(text: largo, style: DefaultTextStyle.of(tester.element(find.text(largo).first)).style),
      textDirection: TextDirection.ltr,
    )..layout()).width;
    expect(ajustado, greaterThan(texto + 40));
    expect(ajustado, lessThan(texto + 140));
    expect(ajustado, greaterThan(tester.getSize(find.byType(TotalTecaApp)).width * 0.3));
    expect(
      find.byWidgetPredicate((w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    // Doble clic con un clic a cada lado de la raya (el primero ya dentro de «Tamaño»): también ajusta, y no
    // ordena por tamaño (pedido por el usuario el 18/12/2026: a veces el doble clic fallaba).
    e.ajustes.anchosColumnas['a.nombre'] = 150;
    e.recargarSesion(e.sesion);
    await tester.pumpAndSettle();
    final orden = e.ajustes.ordenArbol;
    final raya = tester.getTopRight(tituloNombre) + const Offset(0, 13);
    await tester.tapAt(raya + const Offset(4, 0));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(raya + const Offset(-4, 3));
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas['a.nombre'], ajustado);
    expect(e.ajustes.ordenArbol, orden);

    // Menú del encabezado: casillas para elegir las columnas (el menú sigue abierto al marcar).
    Future<void> menu() async {
      await tester.tapAt(tester.getCenter(find.text('Nombre').first), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
    }

    await menu();
    expect(find.text('Columnas del árbol'), findsOneWidget);
    await tester.tap(find.text('Unidades').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fecha').last);
    await tester.pumpAndSettle();
    expect(e.ajustes.columnasArbol, isNot(contains('unidades')));
    expect(e.ajustes.columnasArbol, contains('fecha'));
    // «Anchos iniciales» quita los anchos elegidos.
    await tester.tap(find.text('Anchos iniciales'));
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas.keys.where((k) => k.startsWith('a.')), isEmpty);
    expect(find.text('Fecha'), findsWidgets);
    // «Restablecer columnas»: vuelven las de siempre.
    await menu();
    await tester.tap(find.text('Restablecer columnas'));
    await tester.pumpAndSettle();
    expect(e.ajustes.columnasArbol, ['tamano', 'unidades']);
    expect(tester.takeException(), isNull);
    e.cerrarTodos();
  });

  test('anchos y columnas del árbol se recuerdan al volver a abrir (portable)', () {
    final prog = Directory.systemTemp.createTempSync('tt_prog_TotalTeca_');
    addTearDown(() => prog.deleteSync(recursive: true));
    File(p.join(prog.path, 'portable.txt')).writeAsStringSync('');
    final a = Ajustes.cargar(carpetaPrograma: prog.path);
    a.anchosColumnas['a.nombre'] = 321;
    a.anchosColumnas['a.tamano'] = 77;
    a.columnasArbol = ['tamano', 'fecha'];
    a.guardar();
    final b = Ajustes.cargar(carpetaPrograma: prog.path);
    expect(b.anchosColumnas['a.nombre'], 321);
    expect(b.anchosColumnas['a.tamano'], 77);
    expect(b.columnasArbol, ['tamano', 'fecha']);
  });

  // n265 (vídeo del usuario): con el catálogo guardado (sin «sin guardar»), el doble clic en la raya de
  // «Nombre» dejaba el nombre del catálogo, en negrita, cortado con «…» (faltaba el margen derecho de la fila).
  testWidgets('Doble clic en «Nombre»: el nombre del catálogo en negrita cabe entero', (tester) async {
    tester.view.physicalSize = const Size(1500, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_ajuste_raiz_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    const largo = 'COPIA EJEMPLO Lista WWW 010101 - Abr25';
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, '$largo.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'REPERTORIO', grupo: null);
      await e.sesion.catalogo!.guardar();
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();
    final tituloNombre = find.ancestor(of: find.text('Nombre').first, matching: find.byType(SizedBox)).first;
    final raya = tester.getTopRight(tituloNombre) + const Offset(-4, 13);
    await tester.tapAt(raya);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(raya);
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas['a.nombre'], isNotNull);
    final nombre = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(largo).first, matching: find.byType(RichText)).first,
    );
    expect(nombre.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tableta Android: mantener pulsado un título del árbol abre el menú de columnas', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_columnas_arbol_tactil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Uno.tteca')));
    e.conectadas.parar();
    e.verCatalogo();
    await tester.pumpAndSettle();
    expect(find.text('Fecha'), findsNothing);
    // En el título «Unidades» (antes salía el globo «Clic: ordenar…; otro clic: al revés»).
    await tester.longPress(find.text('Unidades').first);
    await tester.pumpAndSettle();
    expect(find.text('Fecha'), findsWidgets, reason: 'no se abrió el menú de columnas');
    expect(find.textContaining('otro clic'), findsNothing);
    expect(tester.takeException(), isNull);
    e.cerrarTodos();
  });
}
