// Al añadir una unidad sin grupo elegido, se propone uno según el tipo de disco (no «Sin grupo»).
// Necesita la biblioteca compilada: TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/iconos.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Añadir: grupo propuesto por el tipo de disco', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_sugerido_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = Directory(p.join(dir.path, 'a'))..createSync();
    File(p.join(a.path, 'x.txt')).writeAsStringSync('x');
    final b = Directory(p.join(dir.path, 'b'))..createSync();
    File(p.join(b.path, 'y.txt')).writeAsStringSync('y');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    e.verCatalogo();
    await tester.pumpAndSettle();
    final esperado = grupoPorContenido(a.path, Catalogo.volumen(a.path)?.soporteMostrado ?? 0);

    Future<void> esperar() async {
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        if (e.tarea == null && i > 3) break;
      }
      await tester.pumpAndSettle();
    }

    Future<void> anadir(String ruta, String nombre) async {
      final ctx = tester.element(find.byType(Scaffold).first);
      anadirUnidad(ctx, e, ruta);
      await esperar();
      expect(find.text('Añadir unidad o carpeta'), findsOneWidget);
      await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)).first,
        nombre,
      );
      await tester.pump();
    }

    // Primera vez: el grupo no existe; se propone crearlo con ese nombre.
    await anadir(a.path, 'Disco A');
    expect(find.text('＋ Grupo nuevo…'), findsOneWidget);
    expect(find.widgetWithText(TextField, esperado), findsOneWidget);
    expect(find.textContaining('Propuesto por el tipo de disco'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Añadir'));
    await esperar();
    final g = e.grupos.singleWhere((x) => x.nombre == esperado);
    expect(e.unidadesDeGrupo(g.id).map((u) => u.nombre), ['Disco A']);
    expect(e.unidadesSinGrupo(), isEmpty);

    // Segunda vez: ya existe, sale elegido.
    e.seleccionar(NodoRaiz());
    await anadir(b.path, 'Disco B');
    expect(find.text('＋ Grupo nuevo…'), findsNothing);
    expect(find.text('Propuesto por el tipo de disco y lo que tiene. Puedes elegir otro grupo.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Añadir'));
    await esperar();
    expect(e.grupos.where((x) => x.nombre == esperado).length, 1);
    expect(e.unidadesDeGrupo(g.id).map((u) => u.nombre).toSet(), {'Disco A', 'Disco B'});

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
