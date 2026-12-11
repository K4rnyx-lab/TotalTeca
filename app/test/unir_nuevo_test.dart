// «Unir catálogos…» → «En un catálogo nuevo…»: el nuevo tiene lo de los dos, queda «sin guardar» y, al
// cerrarlo, pregunta si se guarda.
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/unir.dart';

import 'fuentes_prueba.dart';

class _Guardar extends FileSelectorPlatform {
  _Guardar(this.ruta);
  final String ruta;
  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async => FileSaveLocation(ruta);
}

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Unir en un catálogo nuevo', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_unir_nuevo_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('hola');
    final nuevo = p.join(dir.path, 'Prueba unión.tteca');
    FileSelectorPlatform.instance = _Guardar(nuevo);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      final g = e.catalogo!.crearGrupo('Archivo');
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A', grupo: g);
      await e.abrir(p.join(dir.path, 'Dos.tteca'));
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco B');
    });
    e.conectadas.parar();
    for (final s in e.sesiones) {
      e.recargarSesion(s);
    }
    await tester.pump();
    final ctx = tester.element(find.byType(Scaffold).first);

    var hecho = false;
    unirCatalogos(ctx, e).then((_) => hecho = true);
    await tester.pumpAndSettle();
    await tester.tap(find.text('En un catálogo nuevo…').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unir'));
    for (var i = 0; i < 100 && !hecho; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(hecho, isTrue);
    final u = e.sesionDe(nuevo)!;
    expect(u.unidades.map((x) => x.nombre).toSet(), {'Disco A', 'Disco B'});
    expect(u.grupos.map((g) => g.nombre).toSet(), containsAll(['Uno', 'Dos']));
    expect(u.catalogo!.cambiosSinGuardar, isTrue);

    // Al cerrarlo, pregunta si se guarda.
    e.activar(u);
    cerrarCatalogo(ctx, e);
    await tester.pumpAndSettle();
    expect(find.text('¿Guardar los cambios en «Prueba unión.tteca»?'), findsOneWidget);
    await tester.tap(find.text('No guardar'));
    await tester.pumpAndSettle();
    expect(e.sesionDe(nuevo), isNull);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
  });
}
