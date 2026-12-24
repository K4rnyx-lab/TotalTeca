// Pantalla Duplicados. Necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/pantallas/duplicados.dart';

import 'fuentes_prueba.dart';

void main() {
  late Directory trabajo, datos;
  setUpAll(cargarFuentesReales);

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
      await tester.tap(find.text('Buscar duplicados').last);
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

  testWidgets('en táctil la flecha de un grupo se acierta en todo su hueco y tocar el grupo lo pliega', (tester) async {
    // P605, APK 15: la flecha de 20 px no siempre plegaba.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(1280, 800);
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
    await tester.runAsync(() async {
      await tester.tap(find.text('Buscar duplicados').last);
      for (var i = 0; i < 50 && e.duplicados.resultado == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('playa.jpg'), findsNWidgets(3));
    final flecha = find.byKey(const ValueKey('flecha-duplicados playa.jpg'));
    final r = tester.getRect(flecha);
    expect(r.width, greaterThanOrEqualTo(36));
    expect(r.height, greaterThanOrEqualTo(40));
    // Un toque cerca del borde del hueco (no sobre el dibujo) pliega al momento, sin esperar al doble toque.
    await tester.tapAt(r.topLeft + const Offset(3, 4));
    await tester.pump();
    expect(find.text('playa.jpg'), findsOneWidget);
    await tester.tapAt(r.bottomRight - const Offset(3, 4));
    await tester.pump();
    expect(find.text('playa.jpg'), findsNWidgets(3));
    // Tocar el nombre del grupo también lo pliega.
    await tester.tap(find.text('playa.jpg').first);
    await tester.pump();
    expect(find.text('playa.jpg'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.runAsync(() async => e.cerrarTodos());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('columnas como en las demás listas, «Todos» y opciones sin barra (n265)', (tester) async {
    tester.view.physicalSize = const Size(1536, 640);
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
    await tester.pumpAndSettle();
    // Las opciones de la izquierda caben sin desplazarse, con su propio botón de buscar.
    final opciones = tester.state<ScrollableState>(
      find.descendant(of: find.byKey(const ValueKey('opciones-duplicados')), matching: find.byType(Scrollable)).first,
    );
    expect(opciones.position.maxScrollExtent, 0);
    expect(find.byKey(const ValueKey('buscar-duplicados-izquierda')), findsOneWidget);
    // «Todos» entre los máximos (0 = sin límite).
    await tester.tap(find.text('5.000'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todos').last);
    await tester.pumpAndSettle();
    expect(e.duplicados.limite, 0);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('buscar-duplicados-izquierda')));
      for (var i = 0; i < 50 && e.duplicados.resultado == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(e.duplicados.resultado!.grupos, hasLength(2));

    // Doble clic en la raya de «Nombre»: se ajusta a lo escrito.
    final titulos = find.byKey(const ValueKey('titulos-duplicados'));
    final nombre = find.descendant(of: titulos, matching: find.text('Nombre'));
    final antes = e.ajustes.anchosColumnas['dup.nombre'];
    expect(antes, isNull);
    final raya = tester.getTopLeft(nombre) + const Offset(320 - 10, 10);
    await tester.tapAt(raya);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(raya);
    await tester.pumpAndSettle();
    expect(e.ajustes.anchosColumnas['dup.nombre'], isNotNull);
    expect(e.ajustes.anchosColumnas['dup.nombre'], lessThan(320));

    // Botón derecho en los títulos: quitar «Tipo».
    expect(find.descendant(of: titulos, matching: find.text('Tipo')), findsOneWidget);
    await tester.tap(nombre, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Mostrar todas las columnas'), findsOneWidget);
    await tester.tap(find.text('Tipo').last);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.ajustes.columnasOcultas['dup'], ['tipo']);
    expect(find.descendant(of: titulos, matching: find.text('Tipo')), findsNothing);

    // Clic en el título «Copias»: ordena por número de copias.
    await tester.tap(find.descendant(of: titulos, matching: find.text('Copias')));
    await tester.pumpAndSettle();
    expect(e.duplicados.orden, 'copias');

    // Todas las columnas ordenan (n266): «Se liberaría», «Unidad», «Ubicación», «Fecha»; otro clic, al revés.
    for (final (titulo, orden) in [('Se liberaría', 'ahorro'), ('Unidad', 'unidad'), ('Ubicación', 'ubicacion')]) {
      await tester.tap(find.descendant(of: titulos, matching: find.text(titulo)));
      await tester.pumpAndSettle();
      expect(e.duplicados.orden, orden);
      expect(e.duplicados.ordenInverso, isFalse);
    }
    await tester.tap(find.descendant(of: titulos, matching: find.text('Ubicación')));
    await tester.pumpAndSettle();
    expect(e.duplicados.ordenInverso, isTrue);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async => e.cerrarTodos());
  });
}
