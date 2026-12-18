// Buscar: cuando hay más resultados que el tope, «Ver todos» los enseña (como CD Bank) y se recuerda para las
// siguientes búsquedas (pedido por el usuario en la n265).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/pantallas/buscar.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  testWidgets('Ver todos quita el tope y se recuerda', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_todos_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    for (var i = 0; i < 250; i++) {
      File(p.join(datos.path, 'Canción $i.mp3')).writeAsStringSync('x');
    }
    File(p.join(datos.path, 'Otra.txt')).writeAsStringSync('x');
    final e = EstadoApp(
      Ajustes.enMemoria()
        ..abrirUltimos = false
        ..limiteBuscar = 200,
    );
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'UNIDAD1');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e
      ..enInicio = false
      ..modulo = Modulo.buscar
      ..notifyListeners();
    await tester.pumpAndSettle();
    expect(find.byType(VistaBuscar), findsOneWidget);

    Future<void> esperar() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField).first, '*.mp3');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await esperar();
    expect(find.text('Se muestran los 200 primeros resultados.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ver-todos')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ver-todos')));
    await esperar();
    expect(find.text('250 resultados'), findsOneWidget);
    expect(find.byKey(const ValueKey('ver-todos')), findsNothing);
    // «Ver todos» vale para esta búsqueda; se puede volver a los primeros (n266).
    expect(e.ajustes.limiteBuscar, 200);
    expect(find.byKey(const ValueKey('ver-primeros')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ver-primeros')));
    await esperar();
    expect(find.text('Se muestran los 200 primeros resultados.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ver-todos')), findsOneWidget);

    // La siguiente búsqueda vuelve a usar «Mostrar como máximo» (200).
    await tester.tap(find.byKey(const ValueKey('ver-todos')));
    await esperar();
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await esperar();
    expect(find.text('Se muestran los 200 primeros resultados.'), findsOneWidget);
    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });
}
