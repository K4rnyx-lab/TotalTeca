import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/buscar.dart';
import 'package:totalteca/util/antiguedad.dart';
import 'package:totalteca/util/busquedas_guardadas.dart';

void main() {
  const peliculas = BusquedaGuardada(
    nombre: 'Películas grandes',
    texto: '"star wars" -trailer',
    ambito: AmbitoBusqueda.unidad,
    unidad: 'Disco Pelis',
    que: 1,
    categorias: ['Vídeo'],
    extensiones: 'mkv, mp4',
    tamanoMin: '1,5',
    tamanoMax: '50',
    unidadTamano: 'GB',
    limite: 5000,
  );

  test('búsqueda guardada: se serializa con todos sus filtros', () {
    final b = BusquedaGuardada.fromJson(jsonDecode(jsonEncode(peliculas.toJson())))!;
    expect(b.nombre, 'Películas grandes');
    expect(b.texto, '"star wars" -trailer');
    expect(b.ambito, AmbitoBusqueda.unidad);
    expect(b.unidad, 'Disco Pelis');
    expect(b.que, 1);
    expect(b.categorias, ['Vídeo']);
    expect(b.extensiones, 'mkv, mp4');
    expect(b.tamanoMin, '1,5');
    expect(b.tamanoMax, '50');
    expect(b.unidadTamano, 'GB');
    expect(b.limite, 5000);
    expect(b.resumen, contains('Desde 1,5 GB'));
    // Datos raros o incompletos no rompen nada.
    expect(BusquedaGuardada.fromJson({'texto': 'x'}), isNull);
    expect(BusquedaGuardada.fromJson('x'), isNull);
    final raro = BusquedaGuardada.fromJson({'nombre': 'a', 'ambito': 'otro', 'unidad_tamano': 'TB', 'que': 9})!;
    expect(raro.ambito, AmbitoBusqueda.todo);
    expect(raro.unidadTamano, 'MB');
    expect(raro.que, 0);
  });

  test('guardar con un nombre que ya existe la reemplaza en su sitio', () {
    var lista = conBusqueda(const [], peliculas);
    lista = conBusqueda(lista, const BusquedaGuardada(nombre: 'Música', texto: 'beatles'));
    expect(indiceBusqueda(lista, 'PELÍCULAS GRANDES'), 0);
    lista = conBusqueda(lista, const BusquedaGuardada(nombre: 'películas grandes', texto: 'otra'));
    expect(lista.length, 2);
    expect(lista[0].texto, 'otra');
    expect(lista[1].nombre, 'Música');
    expect(peliculas.conNombre('Nuevo').extensiones, 'mkv, mp4');
  });

  test('búsquedas guardadas y aviso de antigüedad: se guardan en los ajustes', () {
    final dir = Directory.systemTemp.createTempSync('tt_guardadas_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'portable.txt')).writeAsStringSync('');
    final a = Ajustes.cargar(carpetaPrograma: dir.path);
    expect(a.busquedasGuardadas, isEmpty);
    expect(a.mesesSinActualizar, 6);
    expect(a.avisarSinFecha, isFalse);
    a.busquedas = ['reciente'];
    a.busquedasGuardadas = [peliculas];
    a.mesesSinActualizar = 12;
    a.avisarSinFecha = true;
    a.guardar();
    final b = Ajustes.cargar(carpetaPrograma: dir.path);
    expect(b.busquedas, ['reciente']); // el historial sigue aparte
    expect(b.busquedasGuardadas.single.toJson(), peliculas.toJson());
    expect(b.mesesSinActualizar, 12);
    expect(b.avisarSinFecha, isTrue);
  });

  Unidad unidad({String modificada = '', String catalogada = ''}) =>
      Unidad.desdeJson({'id': 1, 'name': 'Disco', 'modified_at': modificada, 'cataloged_at': catalogada});

  test('texto «hace X meses/años»', () {
    final hoy = DateTime(2026, 12, 8);
    expect(haceTiempo(DateTime(2026, 12, 8), hoy), 'hoy');
    expect(haceTiempo(DateTime(2026, 12, 7), hoy), 'hace 1 día');
    expect(haceTiempo(DateTime(2026, 11, 20), hoy), 'hace 18 días');
    expect(haceTiempo(DateTime(2026, 11, 8), hoy), 'hace 1 mes');
    expect(haceTiempo(DateTime(2026, 5, 1), hoy), 'hace 7 meses');
    expect(haceTiempo(DateTime(2026, 5, 9), hoy), 'hace 6 meses'); // aún no se cumplen los 7
    expect(haceTiempo(DateTime(2025, 12, 8), hoy), 'hace 1 año');
    expect(haceTiempo(DateTime(2025, 11, 1), hoy), 'hace 1 año y 1 mes');
    expect(haceTiempo(DateTime(2023, 9, 1), hoy), 'hace 3 años y 3 meses');
    expect(mesesEntre(DateTime(2027, 1, 1), hoy), 0); // fecha futura (reloj mal puesto)
  });

  test('cuándo toca avisar de una unidad sin actualizar', () {
    final hoy = DateTime(2026, 12, 8);
    String? aviso(Unidad u, int meses, {bool sinFecha = false}) =>
        avisoSinActualizarUnidad(u, meses: meses, avisarSinFecha: sinFecha, ahora: hoy);
    final vieja = unidad(modificada: '2026-05-01T10:00:00', catalogada: '2020-01-01T10:00:00');
    expect(aviso(vieja, 6), 'Sin actualizar desde hace 7 meses');
    expect(aviso(vieja, 12), isNull);
    expect(aviso(vieja, 0), isNull); // «Nunca avisar»
    expect(aviso(unidad(modificada: '2026-11-01 10:00:00'), 6), isNull);
    expect(aviso(unidad(modificada: '2026-11-01 10:00:00'), 1), 'Sin actualizar desde hace 1 mes');
    // Sin fecha de actualización: cuenta la de cuando se añadió.
    expect(aviso(unidad(catalogada: '2024-12-08'), 12), 'Sin actualizar desde hace 2 años');
    // Sin ninguna fecha (algunas importadas de CD Bank): solo si se activa.
    expect(aviso(unidad(), 6), isNull);
    expect(aviso(unidad(), 6, sinFecha: true), 'No consta cuándo se leyó');
    expect(aviso(unidad(), 0, sinFecha: true), isNull);
  });

  // Necesita la biblioteca compilada: TOTALTECA_LIB=../build/libtotalteca.so flutter test
  testWidgets('pantalla Buscar: guardar una búsqueda, limpiar y aplicarla con un clic', (tester) async {
    tester.view.physicalSize = const Size(1600, 1600); // que se vean todas las opciones de la izquierda
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final trabajo = Directory.systemTemp.createTempSync('tt_buscar_');
    final datos = Directory.systemTemp.createTempSync('tt_buscar_datos_');
    addTearDown(() {
      trabajo.deleteSync(recursive: true);
      datos.deleteSync(recursive: true);
    });
    File(p.join(datos.path, 'playa.jpg')).writeAsBytesSync(List.filled(5000, 1));
    File(p.join(datos.path, 'notas.txt')).writeAsStringSync('hola');
    final e = EstadoApp(Ajustes.enMemoria());
    await tester.runAsync(() async {
      await e.abrir(p.join(trabajo.path, 'Uno.tteca'));
      await e.catalogo!.anadirUnidad(datos.path, nombre: 'Disco A');
    });
    e.recargar();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: e,
            builder: (_, _) => VistaBuscar(estado: e),
          ),
        ),
      ),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Extensiones o nombres'), 'jpg');
    await tester.enterText(find.widgetWithText(TextField, 'Desde'), '1');
    await tester.tap(find.text('MB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GB').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar búsqueda…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Fotos');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final g = e.ajustes.busquedasGuardadas.single;
    expect(g.nombre, 'Fotos');
    expect(g.extensiones, 'jpg');
    expect(g.tamanoMin, '1');
    expect(g.unidadTamano, 'GB');

    // Guardar otra vez con el mismo nombre pregunta si reemplazar.
    await tester.enterText(find.widgetWithText(TextField, 'Desde'), '');
    await tester.tap(find.text('Guardar búsqueda…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'fotos');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Reemplazar búsqueda guardada'), findsOneWidget);
    await tester.tap(find.text('Reemplazar'));
    await tester.pumpAndSettle();
    expect(e.ajustes.busquedasGuardadas.single.tamanoMin, '');

    // Limpiar y aplicarla desde el menú: rellena los filtros y busca.
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar(); // «Guardada…»
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Limpiar'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'jpg'), findsNothing);
    await tester.tap(find.text('Búsquedas guardadas (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('fotos'));
    for (var i = 0; i < 100 && e.resultados == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'jpg'), findsOneWidget);
    expect([for (final x in e.resultados!) x.nombre], ['playa.jpg']);
    expect(e.ajustes.busquedas, isEmpty); // sin texto no va al historial de recientes

    // Eliminar pide confirmación.
    await tester.tap(find.text('Búsquedas guardadas (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar búsqueda guardada'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();
    expect(e.ajustes.busquedasGuardadas, isEmpty);
    await tester.runAsync(() async => e.cerrarTodos());
  });
  test('guarda también las etiquetas (por nombre) y las estrellas mínimas', () {
    const b = BusquedaGuardada(nombre: 'Favoritas', etiquetas: ['Favoritos'], valoracionMin: 4);
    final c = BusquedaGuardada.fromJson(b.toJson())!;
    expect(c.etiquetas, ['Favoritos']);
    expect(c.valoracionMin, 4);
    expect(c.resumen, contains('Etiquetas: Favoritos'));
    expect(BusquedaGuardada.fromJson({'nombre': 'x', 'valoracion_min': 9})!.valoracionMin, 5);
  });
}
