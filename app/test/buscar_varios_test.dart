// Buscar encuentra también unidades y grupos por su nombre y puede mirar en todos los catálogos abiertos o en uno
// (pedido por el usuario el 28/12/2026, portable n281: «Calígula», «edades»… no salían).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/buscar.dart';
import 'package:totalteca/util/busquedas_guardadas.dart';
import 'package:totalteca/util/coincide_nombre.dart';

import 'fuentes_prueba.dart';

void main() {
  setUpAll(cargarFuentesReales);

  test('coincideConsulta sigue las reglas del índice de búsqueda', () {
    expect(coincideConsulta('caligula', 'Calígula (1979)'), isTrue);
    expect(coincideConsulta('CALÍGULA', 'Calígula (1979)'), isTrue);
    expect(coincideConsulta('edades lulu', 'Las edades de Lulú (1990)'), isTrue);
    expect(coincideConsulta('edad', 'Las edades de Lulú (1990)'), isTrue); // por el principio
    expect(coincideConsulta('dades', 'Las edades de Lulú (1990)'), isFalse);
    expect(coincideConsulta('"edades de lulu"', 'Las edades de Lulú (1990)'), isTrue);
    expect(coincideConsulta('"lulu de edades"', 'Las edades de Lulú (1990)'), isFalse);
    expect(coincideConsulta('edades -almudena', 'Edades de Lulu - Almudena Grandes (1993)'), isFalse);
    expect(coincideConsulta('caligula O lulu', 'Las edades de Lulú (1990)'), isTrue);
    expect(coincideConsulta('dragon ball', 'Dragon Ball Z - Volumen 3'), isTrue);
    expect(coincideConsulta('1990', 'Las edades de Lulú (1990)'), isTrue);
    expect(coincideConsulta('nandu', 'Ñandú'), isTrue);
    expect(coincideConsulta('-lulu', 'Las edades de Lulú'), isFalse);
    expect(tienePatronesDeArchivo('*.mp3'), isTrue);
    expect(tienePatronesDeArchivo('queen*.flac'), isTrue);
    expect(tienePatronesDeArchivo('dragon*'), isFalse);
    // Campo «Extensiones o nombres» con unidades y grupos (portable n283: «Amelie» escrito ahí no la encontraba).
    expect(coincideCampoNombres('Amelie', 'Amelie (2001)'), isTrue);
    expect(coincideCampoNombres('amel', 'Amelie (2001)'), isTrue);
    expect(coincideCampoNombres('ame*', 'Amelie (2001)'), isTrue);
    expect(coincideCampoNombres('*2001)', 'Amelie (2001)'), isTrue);
    expect(coincideCampoNombres('mp3', 'Amelie (2001)'), isFalse);
    expect(coincideCampoNombres('*.mp3', 'Amelie (2001)'), isFalse);
    expect(coincideCampoNombres('*.mp3, amelie', 'Amelie (2001)'), isTrue);
    expect(coincideCampoNombres('-amelie', 'Amelie (2001)'), isFalse);
    expect(coincideCampoNombres('-*.tmp', 'Amelie (2001)'), isTrue);
  });

  testWidgets('unidades y grupos por su nombre, en todos los catálogos abiertos o en uno', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_varios_buscar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'Dragon Ball 01.mkv')).writeAsStringSync('x');
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      final c = e.sesion.catalogo!;
      final g = c.crearGrupo('Películas de Calígula');
      await c.anadirUnidad(datos.path, nombre: 'Calígula (1979)', grupo: g);
      await e.abrir(p.join(dir.path, 'Dos.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'Las edades de Lulú (1990)');
    });
    e.conectadas.parar();
    for (final s in e.sesiones) {
      e.recargarSesion(s);
    }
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

    Future<void> buscar(String t) async {
      await tester.enterText(find.byKey(const ValueKey('barra-buscar')), t);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await esperar();
    }

    // Solo el catálogo activo («Dos»): la unidad por su nombre, aunque no tenga ese nombre ningún archivo.
    expect(e.catalogo!.nombre, 'Dos');
    await buscar('edades');
    expect(e.resultados!.map((r) => r.nombre), ['Las edades de Lulú (1990)']);
    expect(e.resultados!.single.clase, ClaseResultado.unidad);
    await buscar('caligula');
    expect(e.resultados, isEmpty);

    // Todos los catálogos abiertos: el grupo y la unidad del otro, y los archivos de los dos.
    await tester.tap(find.byKey(const ValueKey('buscar-catalogo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todos los catálogos abiertos (2)').last);
    await tester.pumpAndSettle();
    expect(e.ajustes.buscarEnTodos, isTrue);
    await buscar('caligula');
    expect(e.resultados!.map((r) => r.nombre), ['Películas de Calígula', 'Calígula (1979)']);
    expect(e.resultados!.last.dondeEsta, 'Películas de Calígula');
    expect(find.text('Catálogo'), findsNWidgets(2)); // módulo y columna del catálogo
    await buscar('dragon ball');
    expect(e.resultados!.length, 2);

    // Doble clic en un resultado del otro catálogo: pasa a ese catálogo y elige la unidad en el árbol.
    await buscar('caligula');
    await tester.tap(find.text('Calígula (1979)').last);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Calígula (1979)').last);
    await tester.pumpAndSettle();
    expect(e.catalogo!.nombre, 'Uno');
    expect(e.modulo, Modulo.catalogo);
    expect(e.seleccion, isA<NodoUnidad>());

    // Al volver a Buscar siguen los mismos resultados (son de todos, no del catálogo activo).
    e
      ..modulo = Modulo.buscar
      ..notifyListeners();
    await tester.pumpAndSettle();
    expect(e.resultados!.length, 2);

    // El nombre escrito en «Extensiones o nombres» también vale, solo o junto con la barra (portable n283).
    await tester.enterText(find.byKey(const ValueKey('buscar-extensiones')), 'Calígula');
    await buscar('');
    expect(e.resultados!.map((r) => r.nombre), ['Películas de Calígula', 'Calígula (1979)']);
    await buscar('caligula');
    expect(e.resultados!.map((r) => r.nombre), ['Películas de Calígula', 'Calígula (1979)']);
    await tester.enterText(find.byKey(const ValueKey('buscar-extensiones')), '');

    // Con patrones de archivos (*.mkv) no salen unidades ni grupos.
    await buscar('dragon*.mkv');
    expect(e.resultados!.every((r) => !r.esContenedor), isTrue);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });

  testWidgets('tras reabrir TotalTeca, Buscar repite la última búsqueda; «Limpiar» la olvida (portable n283)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_ultima_buscar_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final datos = Directory(p.join(dir.path, 'datos'))..createSync();
    File(p.join(datos.path, 'a.txt')).writeAsStringSync('x');
    final ajustes = Ajustes.enMemoria()
      ..abrirUltimos = false
      ..ultimaBusqueda = const BusquedaGuardada(nombre: 'última', texto: 'caligula');
    final e = EstadoApp(ajustes);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Uno.tteca'));
      await e.sesion.catalogo!.anadirUnidad(datos.path, nombre: 'Calígula (1979)');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e
      ..enInicio = false
      ..modulo = Modulo.buscar
      ..notifyListeners();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(e.resultados!.map((r) => r.nombre), ['Calígula (1979)']);
    expect(find.text('caligula'), findsWidgets);
    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();
    expect(e.ajustes.ultimaBusqueda, isNull);

    e.cerrarTodos();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 16));
  });
}
