// Pantalla Duplicados. Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/duplicados.dart';

void main() {
  late Directory trabajo, datos;

  setUp(() {
    trabajo = Directory.systemTemp.createTempSync('tt_dup_');
    datos = Directory.systemTemp.createTempSync('tt_dup_datos_');
    Directory(p.join(datos.path, 'Fotos')).createSync();
    File(p.join(datos.path, 'Fotos', 'playa.jpg')).writeAsBytesSync(List.filled(5000, 1));
    File(p.join(datos.path, 'notas.txt')).writeAsStringSync('hola');
  });
  tearDown(() {
    trabajo.deleteSync(recursive: true);
    datos.deleteSync(recursive: true);
  });

  test('abrir Duplicados desde un grupo limita la búsqueda a sus unidades', () async {
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    final u = await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
    e.recargar();
    e.verDuplicados(unidades: [u]);
    expect(e.modulo, Modulo.duplicados);
    expect(e.duplicados.soloAlgunasUnidades, isTrue);
    expect(e.duplicados.unidades, {u});
    e.verDuplicados(unidades: const []);
    expect(e.duplicados.soloAlgunasUnidades, isFalse);
    e.duplicados.limite = 1000;
    e.duplicados.limpiar();
    expect(e.duplicados.limite, 5000);
    e.cerrarTodos();
  });

  testWidgets('buscar duplicados y ver los grupos con sus copias', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    await tester.runAsync(() async {
      await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco B');
    });
    e.recargar();
    e.verDuplicados();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: e,
            builder: (_, _) => VistaDuplicados(estado: e),
          ),
        ),
      ),
    );
    expect(find.textContaining('Elige qué buscar'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Buscar duplicados'));
      for (var i = 0; i < 50 && e.duplicados.resultado == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    expect(e.duplicados.resultado!.grupos, hasLength(2));
    expect(find.textContaining('2 grupos · 2 copias de más'), findsOneWidget);
    // El que más libera primero, con sus dos copias debajo.
    expect(find.text('playa.jpg'), findsNWidgets(3));
    expect(find.text('Disco A'), findsNWidgets(2));
    // Plegar todo deja solo los grupos.
    await tester.tap(find.byTooltip('Plegar todo'));
    await tester.pump();
    expect(find.text('playa.jpg'), findsOneWidget);
    expect(find.text('Disco A'), findsNothing);
    await tester.tap(find.text('Limpiar'));
    await tester.pump();
    expect(e.duplicados.resultado, isNull);
    await tester.runAsync(() async => e.cerrarTodos());
  });
}
