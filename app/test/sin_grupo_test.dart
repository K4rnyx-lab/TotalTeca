// Opciones de «Sin grupo»: mover todas a un grupo y eliminar todas (con confirmación).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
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
}
