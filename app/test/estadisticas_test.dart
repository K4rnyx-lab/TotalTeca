// Pantalla Estadísticas: cálculos (porcentajes, medida, textos) y pintado con datos de ejemplo.
// La prueba con un catálogo real necesita la biblioteca compilada:
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/estadisticas.dart';
import 'package:totalteca/pantallas/estadisticas.dart';

EstadisticasDetalle _ejemplo() => EstadisticasDetalle.desdeJson(ejemploJson);

const ejemploJson = <String, dynamic>{
  'groups': 2,
  'units': 3,
  'folders': 10,
  'files': 1000,
  'bytes': 50000000000,
  'categories': [
    {'key': 'video', 'files': 100, 'bytes': 40000000000},
    {'key': 'audio', 'files': 600, 'bytes': 6000000000},
    {'key': 'image', 'files': 200, 'bytes': 3000000000},
    {'key': 'document', 'files': 50, 'bytes': 500000000},
    {'key': 'archive', 'files': 10, 'bytes': 400000000},
    {'key': 'program', 'files': 5, 'bytes': 99000000},
    {'key': 'other', 'files': 35, 'bytes': 1000000},
  ],
  'extensions': [
    {'key': 'mkv', 'files': 100, 'bytes': 40000000000},
    {'key': 'mp3', 'files': 600, 'bytes': 6000000000},
    {'key': 'jpg', 'files': 200, 'bytes': 3000000000},
    {'key': '', 'files': 35, 'bytes': 1000000},
  ],
  'media': [
    {'id': 2, 'bluray': true, 'key': 'Blu-ray', 'units': 1, 'files': 100, 'bytes': 40000000000},
    {'id': 4, 'bluray': false, 'key': 'Disco duro', 'units': 2, 'files': 900, 'bytes': 10000000000},
  ],
  'by_group': [
    {'id': 1, 'key': 'Películas', 'units': 1, 'files': 100, 'bytes': 40000000000},
    {'id': 0, 'key': 'Sin grupo', 'units': 2, 'files': 900, 'bytes': 10000000000},
  ],
  'years': [
    {'id': 0, 'files': 35, 'bytes': 1000000},
    {'id': 2019, 'files': 300, 'bytes': 9000000000},
    {'id': 2024, 'files': 665, 'bytes': 40999000000},
  ],
  'largest_units': [
    {
      'id': 7,
      'name': 'Pelis BD',
      'media_type': 2,
      'bluray': true,
      'files': 100,
      'bytes': 40000000000,
      'capacity': 50000000000,
    },
    {'id': 8, 'name': 'Música', 'media_type': 4, 'files': 900, 'bytes': 10000000000, 'capacity': 0},
  ],
};

void main() {
  group('cálculos', () {
    test('porcentajes con coma, sin «,0» y con los extremos', () {
      expect(porcentaje(1, 4), '25\u00A0%');
      expect(porcentaje(1, 8), '12,5\u00A0%');
      expect(porcentaje(0, 10), '0\u00A0%');
      expect(porcentaje(5, 0), '0\u00A0%');
      expect(porcentaje(1, 100000), '<0,1\u00A0%');
      expect(porcentaje(99999, 100000), '>99,9\u00A0%');
      expect(porcentaje(10, 10), '100\u00A0%');
    });

    test('fracción de la barra y valores en la medida elegida', () {
      expect(fraccion(5, 10), 0.5);
      expect(fraccion(5, 0), 0);
      expect(fraccion(20, 10), 1);
      expect(valorLegible(1234, Medida.archivos), '1.234 archivos');
      expect(valorLegible(1, Medida.archivos), '1 archivo');
      expect(valorLegible(4700000000, Medida.tamano), '4,70 GB');
    });

    test('lee el JSON del núcleo y ordena las extensiones por la medida', () {
      final d = _ejemplo();
      expect(d.total(Medida.archivos), 1000);
      expect(d.categorias, hasLength(7));
      expect(d.extensionesPor(Medida.tamano).first.clave, 'mkv');
      expect(d.extensionesPor(Medida.archivos).first.clave, 'mp3');
      expect(d.extensionesPor(Medida.archivos, n: 2), hasLength(2));
      expect(d.aniosConFecha.map((a) => a.id), [2019, 2024]);
      expect(d.sinFecha!.archivos, 35);
      expect(d.mayores.first.clave, 'Pelis BD');
      expect(d.mayores.first.soporte, 2);
      expect(nombreExtension(''), '(sin extensión)');
      expect(nombreCategoria('image'), 'Imágenes');
      final ayuda = ayudaBarra('Vídeo', d.categorias.first, d);
      expect(ayuda, contains('100 archivos (10\u00A0% de los archivos)'));
      expect(ayuda, contains('40.000.000.000 bytes (80\u00A0% del tamaño)'));
    });
  });

  testWidgets('pinta totales, gráficos y cambia entre Archivos y Tamaño', (tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: e,
            builder: (_, _) => VistaEstadisticas(estado: e, datos: _ejemplo()),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Tamaño total'), findsOneWidget);
    expect(find.text('50,0 GB'), findsWidgets);
    expect(find.text('1.000'), findsOneWidget);
    expect(find.text('Por tipo de archivo'), findsOneWidget);
    expect(find.text('Extensiones con más tamaño'), findsOneWidget);
    expect(find.text('.mkv'), findsOneWidget);
    expect(find.text('(sin extensión)'), findsOneWidget);
    expect(find.text('Blu-ray'), findsOneWidget);
    expect(find.text('Películas'), findsOneWidget);
    expect(find.text('2019'), findsOneWidget);
    expect(find.textContaining('Sin fecha: 35 archivos'), findsOneWidget);
    expect(find.text('Pelis BD'), findsOneWidget);
    expect(find.text('80\u00A0%'), findsWidgets); // vídeo: 80 % del tamaño
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.tap(find.text('Archivos').first);
    await tester.pump();
    expect(e.sesion.medidaEstadisticas, Medida.archivos);
    expect(find.text('Extensiones con más archivos'), findsOneWidget);
    expect(find.text('600 archivos'), findsWidgets);
    expect(find.text('60\u00A0%'), findsWidgets); // audio: 60 % de los archivos

    // Al pasar el ratón por el anillo, el centro muestra la categoría.
    final raton = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await raton.addPointer(location: Offset.zero);
    addTearDown(raton.removePointer);
    final anillo = tester.getTopLeft(find.byKey(const ValueKey('anillo')));
    expect(find.text('Total'), findsOneWidget);
    await raton.moveTo(anillo + const Offset(95 + 80, 95)); // a la derecha del centro: audio (60 %)
    await tester.pump();
    expect(find.text('Total'), findsNothing);
    await tester.pump(const Duration(seconds: 11)); // que se quite cualquier ayuda pendiente
  });

  testWidgets('no calcula nada sin pedirlo; «Limpiar» quita lo calculado', (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    // Sin catálogo abierto, la sesión vacía es compartida: puede traer datos de otra prueba.
    e.sesion.estadisticasDetalle = null;
    Widget vista() => MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: e,
          builder: (_, _) => VistaEstadisticas(estado: e),
        ),
      ),
    );
    await tester.pumpWidget(vista());
    await tester.pump();
    expect(e.tarea, isNull);
    expect(e.sesion.estadisticasDetalle, isNull);
    expect(find.textContaining('Pulsa «Calcular»'), findsOneWidget);
    expect(find.text('Calcular'), findsOneWidget);
    // Lo calculado se queda al salir y volver a la pantalla.
    e.sesion.estadisticasDetalle = _ejemplo();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(vista());
    await tester.pump();
    expect(find.text('Tamaño total'), findsOneWidget);
    expect(find.text('Volver a calcular'), findsOneWidget);
    // Los totales del ejemplo no son los del catálogo: avisa en vez de recalcular solo.
    expect(find.textContaining('El catálogo ha cambiado desde que se calcularon'), findsOneWidget);
    await tester.tap(find.text('Limpiar'));
    await tester.pump();
    expect(e.sesion.estadisticasDetalle, isNull);
    expect(find.textContaining('Pulsa «Calcular»'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('las casillas de apartados quitan y ponen paneles; siempre queda uno', (tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria());
    e.sesion.medidaEstadisticas = Medida.tamano; // la sesión vacía es compartida entre pruebas
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: e,
            builder: (_, _) => VistaEstadisticas(estado: e, datos: _ejemplo()),
          ),
        ),
      ),
    );
    await tester.pump();
    Finder chip(String n) => find.widgetWithText(FilterChip, n);
    expect(find.text('Extensiones con más tamaño'), findsOneWidget);
    await tester.tap(chip('Extensiones'));
    await tester.pump();
    expect(find.text('Extensiones con más tamaño'), findsNothing);
    expect(e.ajustes.apartadosEstadisticas & ApartadoEstadisticas.extensiones.bit, 0);
    await tester.tap(chip('Totales'));
    await tester.pump();
    expect(find.text('Tamaño total'), findsNothing);
    // Se quitan todos menos «Años»: ese ya no se puede quitar.
    for (final a in ApartadoEstadisticas.values) {
      if (a != ApartadoEstadisticas.anios && a.en(e.ajustes.apartadosEstadisticas)) {
        await tester.tap(chip(a.nombre));
        await tester.pump();
      }
    }
    expect(e.ajustes.apartadosEstadisticas, ApartadoEstadisticas.anios.bit);
    expect(tester.widget<FilterChip>(chip('Años')).onSelected, isNull);
    expect(find.text('Por año de modificación'), findsOneWidget);
    expect(find.text('Por tipo de archivo'), findsNothing);
    // Y se vuelven a poner.
    await tester.tap(chip('Extensiones'));
    await tester.pump();
    expect(find.text('Extensiones con más tamaño'), findsOneWidget);
    expect(tester.widget<FilterChip>(chip('Años')).onSelected, isNotNull);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('catálogo vacío: aviso en vez de gráficos', (tester) async {
    final e = EstadoApp(Ajustes.enMemoria());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VistaEstadisticas(estado: e, datos: const EstadisticasDetalle()),
        ),
      ),
    );
    expect(find.textContaining('El catálogo está vacío'), findsOneWidget);
  });

  test('el núcleo calcula las estadísticas de un catálogo real', () async {
    final trabajo = Directory.systemTemp.createTempSync('tt_est_');
    final datos = Directory.systemTemp.createTempSync('tt_est_datos_');
    addTearDown(() {
      trabajo.deleteSync(recursive: true);
      datos.deleteSync(recursive: true);
    });
    File(p.join(datos.path, 'cancion.mp3')).writeAsBytesSync(List.filled(3000, 1));
    File(p.join(datos.path, 'foto.jpg')).writeAsBytesSync(List.filled(1000, 1));
    final e = EstadoApp(Ajustes.enMemoria());
    await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
    await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
    final d = await e.catalogo!.estadisticasDetalle();
    expect(d.unidades, 1);
    expect(d.archivos, 2);
    expect(d.bytes, 4000);
    expect(d.categorias.firstWhere((c) => c.clave == 'audio').bytes, 3000);
    expect(d.mayores.single.clave, 'Disco A');
    expect(d.porGrupo.single.clave, 'Sin grupo');
    final informe = p.join(trabajo.path, 'est.html');
    await e.catalogo!.informeEstadisticas('html', informe);
    expect(File(informe).readAsStringSync(), contains('Por tipo de archivo'));
    expect(File(informe).readAsStringSync(), contains('<div class="g"'));
    // Solo los apartados elegidos, por número de archivos.
    await e.catalogo!.informeEstadisticas(
      'html',
      informe,
      apartados: ApartadoEstadisticas.extensiones.bit,
      porArchivos: true,
    );
    final h = File(informe).readAsStringSync();
    expect(h, contains('Extensiones con más archivos'));
    expect(h, contains('Gráfico (archivos)'));
    expect(h, isNot(contains('Por tipo de archivo')));
    e.cerrarTodos();
  });
}
