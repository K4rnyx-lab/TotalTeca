// Cerrar el programa (la X de la ventana, que en Windows avisa por el canal «totalteca/ventana») con una
// sesión rápida que tiene algo dentro: pregunta antes; con «Cancelar» no se cierra. Una consulta sola
// (catálogo consultado) no pregunta.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/catalogo.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  Future<bool?> cerrarVentana(WidgetTester tester) async {
    bool? respuesta;
    const codec = StandardMethodCodec();
    final fin = tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'totalteca/ventana',
      codec.encodeMethodCall(const MethodCall('cerrar')),
      (datos) => respuesta = datos == null ? null : codec.decodeEnvelope(datos) as bool?,
    );
    await tester.pumpAndSettle();
    return (fin, respuesta).$2;
  }

  testWidgets('salir con la sesión rápida llena pregunta', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_salir_rapida_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'a.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      final s = await e.abrirRapida();
      await s.catalogo!.anadirUnidad(dir.path, nombre: 'Disco');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesionRapida!);
    e.verCatalogo();
    await tester.pumpAndSettle();

    await cerrarVentana(tester);
    expect(find.text('¿Cerrar la sesión rápida?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(e.sesionRapida, isNotNull);
    e.cerrarTodos();
  });

  testWidgets('al salir con la X se borran las copias de trabajo de %TEMP%', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_salir_copias_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ruta = p.join(dir.path, 'Prueba.tteca');
    await tester.runAsync(() async {
      final c = await Catalogo.abrir(ruta);
      await c.guardar();
      c.cerrar();
    });
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() => e.abrir(ruta));
    e.conectadas.parar();
    await tester.pumpAndSettle();
    final trabajo = e.catalogo!.rutaTrabajo;
    expect(File(trabajo).existsSync(), isTrue);

    expect(await cerrarVentana(tester), isTrue);
    expect(File(trabajo).existsSync(), isFalse, reason: 'la copia de trabajo se queda en %TEMP%');
    expect(e.sesiones, isEmpty);
  });
}
