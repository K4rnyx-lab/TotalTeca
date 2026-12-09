// Inicio a pantalla completa (1920×1000, como una ventana maximizada en un monitor Full HD) con
// 8 recientes, 6 unidades conectadas y un catálogo abierto: tiene que caber todo sin desplazar.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/util/conectadas.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Inicio cabe sin barra a pantalla completa', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1920, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_inicio_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..recientes = [for (var i = 0; i < 8; i++) 'C:\\Usuarios\\Alguien\\Documentos\\Catálogo $i.tteca'],
    );
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Mi catálogo.tteca')));
    e.verInicio();
    e.conectadas.lista = [
      for (var i = 0; i < 6; i++)
        UnidadConectada(
          '${String.fromCharCode(68 + i)}:\\',
          Volumen.desdeJson({
            'root': '${String.fromCharCode(68 + i)}:\\',
            'label': 'Unidad $i',
            'serial': 'ABCD-${1000 + i}',
            'filesystem': 'NTFS',
            'media_type': i % 4,
            'capacity': 64000000000,
            'free': 1000000000 * (i + 1),
            'external': i.isOdd,
          }),
          null,
        ),
    ];
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    e.conectadas.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final desplazable = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(desplazable.position.maxScrollExtent, 0, reason: 'Inicio necesita desplazarse');
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
