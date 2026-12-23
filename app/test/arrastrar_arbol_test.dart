// Arrastrar en el árbol con el asa ⠿. Con Mayús pulsada: una unidad a otro grupo (Mover / Copiar / Cancelar tras soltar,
// también soltándola encima de una unidad de ese grupo) y un
// grupo a otro catálogo abierto donde ya hay uno con ese nombre (Juntar / Cambiar el nombre / Cancelar).
import 'dart:io';

import 'por_icono.dart';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/util/orden_arbol.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  Future<void> esperar(WidgetTester tester, bool Function() hecho) async {
    for (var i = 0; i < 100 && !hecho(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> arrastrar(
    WidgetTester tester,
    String desde,
    String hasta, {
    bool abajo = false,
    double desplazar = 8,
    bool desdeNombre = false,
  }) async {
    final asa = desdeNombre
        ? find.text(desde).first
        : find.descendant(
            of: find.ancestor(of: find.text(desde), matching: find.byType(Row)).first,
            matching: porIcono(Icons.drag_indicator),
          );
    final g = await tester.startGesture(tester.getCenter(asa));
    // Con el dedo hay que mantener pulsado el asa (¼ s) antes de moverla.
    await tester.pump(Duration(milliseconds: debugDefaultTargetPlatformOverride == TargetPlatform.android ? 400 : 50));
    final fin = tester.getCenter(find.text(hasta).first) + Offset(0, abajo ? desplazar : 0);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(tester.getCenter(asa), fin, i / 10)!);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  testWidgets('Arrastrar con el asa en el árbol', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_arrastrar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..arrastrar = true,
    );
    await tester.pumpWidget(TotalTecaApp(estado: e));
    late SesionCatalogo uno, dos;
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      uno = e.sesion;
      final a = uno.catalogo!.crearGrupo('Fotos');
      final v = uno.catalogo!.crearGrupo('Vídeos');
      await uno.catalogo!.anadirUnidad(datos.path, nombre: 'USBDISK', grupo: a);
      await uno.catalogo!.anadirUnidad(datos.path, nombre: 'SANDISK', grupo: v);
      await e.abrir(p.join(dir.path, 'Dos.tteca'));
      dos = e.sesion;
      dos.catalogo!.crearGrupo('Fotos');
    });
    e.conectadas.parar();
    e.recargarSesion(uno);
    e.recargarSesion(dos);
    e.verCatalogo();
    e.activar(uno);
    for (final u in uno.unidades) {
      e.desplegarHasta(e.rutaUnidad(u.id));
    }
    await tester.pumpAndSettle();
    // Sin Mayús, arrastrar solo ordena: una unidad soltada en otro grupo no hace nada.
    await arrastrar(tester, 'USBDISK', 'Vídeos');
    expect(find.text('Mover o copiar unidad'), findsNothing);
    // Con Mayús se mueve o se copia a otro sitio.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    // Soltada encima de SANDISK (en «Vídeos»): va a «Vídeos». Cancelar no cambia nada.
    await arrastrar(tester, 'USBDISK', 'SANDISK');
    expect(find.text('Mover o copiar unidad'), findsOneWidget);
    expect(find.textContaining('al grupo «Vídeos»'), findsNothing);
    expect(find.textContaining('en el grupo «Vídeos»'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    final videos = uno.grupos.firstWhere((g) => g.nombre == 'Vídeos');
    final fotos = uno.grupos.firstWhere((g) => g.nombre == 'Fotos');
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre), ['SANDISK']);
    await arrastrar(tester, 'USBDISK', 'SANDISK');
    await tester.tap(find.widgetWithText(FilledButton, 'Mover'));
    await tester.pumpAndSettle();
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre).toSet(), {'USBDISK', 'SANDISK'});
    expect(uno.unidadesDeGrupo(fotos.id), isEmpty);
    // Copiar: la original se queda en «Vídeos» y sale una copia en «Fotos».
    await arrastrar(tester, 'SANDISK', 'Fotos');
    await tester.tap(find.widgetWithText(TextButton, 'Copiar'));
    await esperar(tester, () => uno.unidadesDeGrupo(fotos.id).isNotEmpty);
    await tester.pumpAndSettle();
    expect(uno.unidadesDeGrupo(fotos.id).map((u) => u.nombre), ['SANDISK']);
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre).toSet(), {'USBDISK', 'SANDISK'});

    // Grupo «Vídeos» a «Dos»: Copiar.
    await arrastrar(tester, 'Vídeos', 'Dos');
    expect(find.text('Copiar o mover a otro catálogo'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Copiar'));
    await esperar(tester, () => dos.grupos.any((g) => g.nombre == 'Vídeos'));
    await tester.pumpAndSettle();
    final copia = dos.grupos.firstWhere((g) => g.nombre == 'Vídeos');
    expect(dos.unidadesDeGrupo(copia.id).map((u) => u.nombre).toSet(), {'USBDISK', 'SANDISK'});

    // Otra vez: ya existe → «Juntar con el existente»; las unidades repetidas pasan a «… (2)».
    await arrastrar(tester, 'Vídeos', 'Dos');
    await tester.tap(find.widgetWithText(FilledButton, 'Copiar'));
    await tester.pumpAndSettle();
    expect(find.text('Ya hay un grupo con ese nombre'), findsOneWidget);
    await tester.tap(find.text('Juntar con el existente'));
    await esperar(tester, () => dos.unidadesDeGrupo(copia.id).length == 4);
    await tester.pumpAndSettle();
    expect(dos.grupos.where((g) => g.nombre == 'Vídeos'), hasLength(1));
    expect(dos.unidadesDeGrupo(copia.id).map((u) => u.nombre).toSet(), {
      'USBDISK',
      'USBDISK (2)',
      'SANDISK',
      'SANDISK (2)',
    });
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    // Sin Mayús: «Fotos» soltado en la mitad de abajo de «Vídeos» queda detrás, y el orden pasa a «Manual».
    expect(e.ajustes.ordenArbol, OrdenArbol.nombre);
    expect([for (final g in uno.gruposHijos(null)) g.nombre], ['Fotos', 'Vídeos']);
    await arrastrar(tester, 'Fotos', 'Vídeos', abajo: true);
    expect(find.byType(AlertDialog), findsNothing);
    expect(e.ajustes.ordenArbol, OrdenArbol.manual);
    expect([for (final g in uno.gruposHijos(null)) g.nombre], ['Vídeos', 'Fotos']);
    // Y en la pantalla ya está en su sitio nuevo, sin hacer otro clic (prueba del usuario, 15/12/2026).
    double y(String t) => tester.getTopLeft(find.text(t).first).dy;
    expect(y('Vídeos'), lessThan(y('Fotos')));
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Con el dedo (Android): sin Mayús, encima de un grupo mueve y en el borde ordena', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_arrastrar_tactil_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..arrastrar = true,
    );
    await tester.pumpWidget(TotalTecaApp(estado: e));
    late SesionCatalogo uno;
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      uno = e.sesion;
      final a = uno.catalogo!.crearGrupo('Fotos');
      uno.catalogo!.crearGrupo('Vídeos');
      await uno.catalogo!.anadirUnidad(datos.path, nombre: 'USBDISK', grupo: a);
    });
    e.conectadas.parar();
    e.recargarSesion(uno);
    e.verCatalogo();
    for (final u in uno.unidades) {
      e.desplegarHasta(e.rutaUnidad(u.id));
    }
    await tester.pumpAndSettle();
    // Encima de «Vídeos» (sin Mayús, que con el dedo no hay): pregunta mover o copiar. Con el candado abierto
    // se coge la fila entera manteniéndola pulsada (aquí, por el nombre) y no sale el menú (P605, APK 11).
    await arrastrar(tester, 'USBDISK', 'Vídeos', desdeNombre: true);
    expect(find.text('Cambiar nombre…'), findsNothing);
    expect(find.text('Mover o copiar unidad'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Mover'));
    await tester.pumpAndSettle();
    final videos = uno.grupos.firstWhere((g) => g.nombre == 'Vídeos');
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre), ['USBDISK']);
    // En el borde de abajo de otra fila del mismo nivel: lo coloca detrás, sin preguntar.
    expect([for (final g in uno.gruposHijos(null)) g.nombre], ['Fotos', 'Vídeos']);
    // Las filas miden 40 px con el dedo: 15 px por debajo del centro ya es el borde (último 30 %).
    await arrastrar(tester, 'Fotos', 'Vídeos', abajo: true, desplazar: 15);
    expect(find.byType(AlertDialog), findsNothing);
    expect([for (final g in uno.gruposHijos(null)) g.nombre], ['Vídeos', 'Fotos']);

    // Con el candado cerrado, mantener pulsado vuelve a abrir el menú.
    e.ajustes.arrastrar = false;
    e.avisar();
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Fotos').first);
    await tester.pumpAndSettle();
    expect(find.text('Cambiar nombre…'), findsOneWidget);
  });
}
