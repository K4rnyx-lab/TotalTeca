// Unir catálogos abiertos: en uno de ellos, juntando sus grupos, y cada uno como un grupo.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/unir.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Unir catálogos', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_unir_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    late SesionCatalogo uno, dos, tres;
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      uno = e.sesion;
      final f1 = uno.catalogo!.crearGrupo('Fotos');
      await uno.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A', grupo: f1);
      await uno.catalogo!.anadirUnidad(datos.path, nombre: 'Suelta');
      await e.abrir(p.join(dir.path, 'Dos.tteca'));
      dos = e.sesion;
      final f2 = dos.catalogo!.crearGrupo('Fotos');
      await dos.catalogo!.anadirUnidad(datos.path, nombre: 'Disco B', grupo: f2);
      await dos.catalogo!.anadirUnidad(datos.path, nombre: 'Suelta');
      await e.abrir(p.join(dir.path, 'Tres.tteca'));
      tres = e.sesion;
    });
    e.conectadas.parar();
    for (final s in [uno, dos]) {
      e.recargarSesion(s);
    }
    await tester.pump();
    final ctx = tester.element(find.byType(Scaffold).first);

    Future<void> unir(List<String> toques) async {
      var hecho = false;
      unirCatalogos(ctx, e).then((_) => hecho = true);
      await tester.pumpAndSettle();
      for (final t in toques) {
        await tester.ensureVisible(find.text(t).last);
        await tester.tap(find.text(t).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Unir'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Unir'));
      for (var i = 0; i < 100 && !hecho; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(hecho, isTrue);
    }

    // «Dos» en «Uno», juntando grupos (sin «Tres»).
    await unir(['Tres', 'En «Uno»', 'Juntar sus grupos']);
    final fotos = uno.grupos.where((g) => g.nombre == 'Fotos').toList();
    expect(fotos, hasLength(1));
    expect(uno.unidadesDeGrupo(fotos.single.id).map((u) => u.nombre).toSet(), {'Disco A', 'Disco B'});
    expect(uno.unidadesSinGrupo().map((u) => u.nombre).toSet(), {'Suelta', 'Suelta (2)'});
    expect(dos.unidades, hasLength(2)); // el de origen no cambia

    // «Dos» en «Tres», como un grupo.
    await unir(['Uno', 'En «Tres»']);
    final g = tres.grupos.firstWhere((x) => x.nombre == 'Dos');
    expect(tres.unidadesDeGrupo(g.id, conSubgrupos: true).map((u) => u.nombre).toSet(), {'Disco B', 'Suelta'});
    expect(tres.gruposHijos(g.id).single.nombre, 'Fotos');
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
