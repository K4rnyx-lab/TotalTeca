// Esc en el catálogo (pedido por el usuario, 12/12/2026): quita las marcas en cualquier nivel (también dentro
// de una carpeta); luego sube nivel a nivel plegando el árbol hasta dejar solo el catálogo plegado y, otra vez,
// deja el árbol sin nada elegido, con la lista en blanco. Con «Seleccionar», el
// clic en el nombre también marca.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Esc en el catálogo: marcas en una carpeta, luego sin selección', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_esc_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final sub = Directory(p.join(dir.path, 'a', 'Fotos', 'Viaje'))..createSync(recursive: true);
    for (final n in ['uno', 'dos', 'tres']) {
      File(p.join(sub.path, '$n.jpg')).writeAsStringSync('x');
    }
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.conectadas.parar();
    await tester.runAsync(() => e.catalogo!.anadirUnidad(p.join(dir.path, 'a'), nombre: 'Disco A'));
    e.recargar();
    // Dentro de «Fotos/Viaje» (tercer nivel).
    final u = e.unidades.first;
    final fotos = e.subcarpetas(u.id, null).first;
    final viaje = e.subcarpetas(u.id, fotos.id).first;
    e.seleccionar(NodoCarpeta(viaje));
    e.alternarModoSeleccion(); // «Seleccionar»: casillas a la vista
    await tester.pumpAndSettle();

    // Con «Seleccionar», el clic en el NOMBRE marca (antes solo la casilla).
    for (final n in ['uno.jpg', 'tres.jpg']) {
      await tester.tap(find.text(n).last, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }
    expect(e.marcados.length, 2);

    // Con «Seleccionar» pulsado, el primer Esc lo apaga, antes que nada (pedido por el usuario).
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.modoSeleccion, isFalse);
    expect((e.seleccion as NodoCarpeta).carpeta.id, viaje.id);

    // Después, Esc quita las marcas que queden, aunque el foco no esté en la lista.
    if (e.marcados.isNotEmpty) {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
    expect(e.marcados, isEmpty);
    expect(e.sinSeleccion, isFalse);
    expect(find.text('uno.jpg'), findsWidgets);

    // Después, cada Esc sube un nivel y pliega aquel al que llega (la flecha «Subir un nivel» no pliega).
    Future<void> esc() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    final rFotos = e.rutaDeNodo(NodoCarpeta(fotos));
    final rDisco = e.rutaDeNodo(NodoUnidad(u.id));
    e.desplegarHasta('${e.rutaDeNodo(NodoCarpeta(viaje))}/x');
    expect(e.desplegados, containsAll([rDisco, rFotos]));
    await esc(); // Viaje → Fotos (plegada)
    expect(e.seleccion, isA<NodoCarpeta>());
    expect((e.seleccion as NodoCarpeta).carpeta.id, fotos.id);
    expect(e.desplegados.contains(rFotos), isFalse);
    expect(e.desplegados.contains(rDisco), isTrue);
    await esc(); // Fotos → Disco A (plegado)
    expect(e.seleccion, isA<NodoUnidad>());
    expect(e.desplegados.contains(rDisco), isFalse);
    // Hasta el catálogo: todo plegado, solo queda su nombre.
    for (var i = 0; i < 4 && e.seleccion is! NodoRaiz; i++) {
      await esc();
    }
    expect(e.seleccion, isA<NodoRaiz>());
    expect(e.desplegados, isEmpty);
    expect(e.sinSeleccion, isFalse);

    // Otra vez: nada elegido en el árbol y la lista en blanco.
    final titulo = e.tituloSeleccion();
    final antes = find.text(titulo).evaluate().length;
    await esc();
    expect(e.sinSeleccion, isTrue);
    expect(e.ubicacion, isNull);
    expect(find.text('uno.jpg'), findsNothing);
    // La cabecera de la lista también queda en blanco: ni «Catálogo» ni el nombre.
    expect(find.text(titulo).evaluate().length, antes - 1);
    await esc(); // ya no hay nada más que hacer
    expect(e.sinSeleccion, isTrue);

    // Elegir algo en el árbol lo vuelve a mostrar.
    e.seleccionar(NodoCarpeta(viaje));
    await tester.pumpAndSettle();
    expect(e.sinSeleccion, isFalse);
    expect(find.text('uno.jpg'), findsWidgets);

    // En Informes (pedido por el usuario): el primer Esc quita las marcas ahí mismo y el siguiente vuelve
    // al catálogo.
    e.alternarModoSeleccion();
    await tester.pumpAndSettle();
    await tester.tap(find.text('uno.jpg').last, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(e.marcados, isNotEmpty);
    e.alternarModoSeleccion(); // apagado: en Informes, el primer Esc quita las marcas
    e.cambiarModulo(Modulo.informes);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.marcados, isEmpty);
    expect(e.modulo, Modulo.informes);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.modulo, Modulo.catalogo);

    // En otro módulo, con «Seleccionar» pulsado, el primer Esc también lo apaga.
    e.alternarModoSeleccion();
    e.cambiarModulo(Modulo.buscar);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.modoSeleccion, isFalse);
    expect(e.modulo, Modulo.buscar);
  });
}
