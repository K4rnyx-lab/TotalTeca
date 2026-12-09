// Opciones de «Sin grupo»: mover todas a un grupo y eliminar todas (con confirmación).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/destino.dart';
import 'package:totalteca/pantallas/menus.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('«Sin grupo»: mover todas y eliminar todas', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_singrupo_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      for (var i = 0; i < 3; i++) {
        await e.catalogo!.anadirUnidad(datos.path, nombre: 'Suelta $i');
      }
    });
    e.conectadas.parar();
    e.catalogo!.crearGrupo('Destino');
    e.recargar();
    await tester.pump();
    expect(e.unidadesSinGrupo(), hasLength(3));
    final ctx = tester.element(find.byType(Scaffold).first);

    // Mover todas a «Destino».
    final mover = moverSinGrupo(ctx, e);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Destino').last);
    await tester.pumpAndSettle();
    await mover;
    expect(e.unidadesSinGrupo(), isEmpty);

    // Vuelven a «Sin grupo» y se eliminan todas (pide confirmación).
    for (final u in e.unidadesDeGrupo(e.grupos.first.id)) {
      e.catalogo!.moverUnidad(u.id, null);
    }
    e.recargar();
    await tester.pump();
    expect(e.unidadesSinGrupo(), hasLength(3));
    final eliminar = eliminarNodo(ctx, e, const NodoSinGrupo());
    await tester.pumpAndSettle();
    expect(find.text('Eliminar todas las unidades de «Sin grupo»'), findsOneWidget);
    await tester.tap(find.text('Eliminar todas'));
    var hecho = false;
    eliminar.then((_) => hecho = true);
    for (var i = 0; i < 100 && !hecho; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(hecho, isTrue);
    expect(e.unidadesSinGrupo(), isEmpty);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Copiar un grupo con sus subgrupos y unidades', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_copiargrupo_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      final c = e.catalogo!;
      final a = c.crearGrupo('Música');
      final b = c.crearGrupo('Rock', padre: a);
      await c.anadirUnidad(datos.path, nombre: 'Disco 1', grupo: a);
      await c.anadirUnidad(datos.path, nombre: 'Disco 2', grupo: b);
    });
    e.conectadas.parar();
    e.recargar();
    await tester.pump();
    final g = e.grupos.firstWhere((x) => x.nombre == 'Música');
    final ctx = tester.element(find.byType(Scaffold).first);
    final copiar = copiarOMoverVarias(ctx, e, e.unidadesDeGrupo(g.id, conSubgrupos: true), que: 'el grupo', grupo: g);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Copiar'));
    var hecho = false;
    copiar.then((_) => hecho = true);
    for (var i = 0; i < 100 && !hecho; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(hecho, isTrue);
    expect(e.grupos.where((x) => x.nombre == 'Música'), hasLength(2));
    expect(e.grupos.where((x) => x.nombre == 'Rock'), hasLength(2));
    final copia = e.grupos.firstWhere((x) => x.nombre == 'Música' && x.id != g.id);
    expect(e.unidadesDeGrupo(copia.id).map((u) => u.nombre), ['Disco 1']);
    final rock = e.gruposHijos(copia.id).single;
    expect(e.unidadesDeGrupo(rock.id).map((u) => u.nombre), ['Disco 2']);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
