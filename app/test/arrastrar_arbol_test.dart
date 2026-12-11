// Arrastrar en el árbol con el asa ⠿: una unidad a otro grupo (Mover / Copiar / Cancelar tras soltar,
// también soltándola encima de una unidad de ese grupo) y un
// grupo a otro catálogo abierto donde ya hay uno con ese nombre (Juntar / Cambiar el nombre / Cancelar).
import 'dart:io';

import 'por_icono.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  Future<void> esperar(WidgetTester tester, bool Function() hecho) async {
    for (var i = 0; i < 100 && !hecho(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> arrastrar(WidgetTester tester, String desde, String hasta) async {
    final asa = find.descendant(
      of: find.ancestor(of: find.text(desde), matching: find.byType(Row)).first,
      matching: porIcono(Icons.drag_indicator),
    );
    final g = await tester.startGesture(tester.getCenter(asa));
    await tester.pump(const Duration(milliseconds: 50));
    final fin = tester.getCenter(find.text(hasta).first);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(tester.getCenter(asa), fin, i / 10)!);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  testWidgets('Arrastrar con el asa en el árbol', (tester) async {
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
      await uno.catalogo!.anadirUnidad(datos.path, nombre: 'KINGSTON', grupo: a);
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
    // Soltada encima de SANDISK (en «Vídeos»): va a «Vídeos». Cancelar no cambia nada.
    await arrastrar(tester, 'KINGSTON', 'SANDISK');
    expect(find.text('Mover o copiar unidad'), findsOneWidget);
    expect(find.textContaining('al grupo «Vídeos»'), findsNothing);
    expect(find.textContaining('en el grupo «Vídeos»'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    final videos = uno.grupos.firstWhere((g) => g.nombre == 'Vídeos');
    final fotos = uno.grupos.firstWhere((g) => g.nombre == 'Fotos');
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre), ['SANDISK']);
    await arrastrar(tester, 'KINGSTON', 'SANDISK');
    await tester.tap(find.widgetWithText(FilledButton, 'Mover'));
    await tester.pumpAndSettle();
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre).toSet(), {'KINGSTON', 'SANDISK'});
    expect(uno.unidadesDeGrupo(fotos.id), isEmpty);
    // Copiar: la original se queda en «Vídeos» y sale una copia en «Fotos».
    await arrastrar(tester, 'SANDISK', 'Fotos');
    await tester.tap(find.widgetWithText(TextButton, 'Copiar'));
    await esperar(tester, () => uno.unidadesDeGrupo(fotos.id).isNotEmpty);
    await tester.pumpAndSettle();
    expect(uno.unidadesDeGrupo(fotos.id).map((u) => u.nombre), ['SANDISK']);
    expect(uno.unidadesDeGrupo(videos.id).map((u) => u.nombre).toSet(), {'KINGSTON', 'SANDISK'});

    // Grupo «Vídeos» a «Dos»: Copiar.
    await arrastrar(tester, 'Vídeos', 'Dos');
    expect(find.text('Copiar o mover a otro catálogo'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Copiar'));
    await esperar(tester, () => dos.grupos.any((g) => g.nombre == 'Vídeos'));
    await tester.pumpAndSettle();
    final copia = dos.grupos.firstWhere((g) => g.nombre == 'Vídeos');
    expect(dos.unidadesDeGrupo(copia.id).map((u) => u.nombre).toSet(), {'KINGSTON', 'SANDISK'});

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
      'KINGSTON',
      'KINGSTON (2)',
      'SANDISK',
      'SANDISK (2)',
    });
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
