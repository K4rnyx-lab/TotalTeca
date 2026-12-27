// «Añadir al catálogo…» de juegos y libros en papel (unidad sin archivos, soporte 8 o 9, datos en las notas, grupo
// propuesto «Juegos › Consola» que se crea si falta, todo en un paso de deshacer) y «¿Añadir otra?» tras añadir
// (como CD Bank): la lista de unidades conectadas y, con un lector, leer solo el siguiente disco. Datos inventados.
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/anadir_objeto_test.dart
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
// ignore: depend_on_referenced_packages
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/nucleo/catalogo.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/pantallas/acciones.dart';
import 'package:totalteca/pantallas/anadir_articulo.dart';
import 'package:totalteca/pantallas/anadir_objeto.dart';
import 'package:totalteca/pantallas/iconos.dart';
import 'package:totalteca/util/conectadas.dart';

/// Selector de archivos que se cierra sin elegir nada.
class _SinElegir extends FileSelectorPlatform {
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => null;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('tt_objeto_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('notas de la ficha y la carátula guardada en ellas', () {
    final n = notasDeFicha(
      [('Plataforma', 'Super Nintendo'), ('Año', '1992'), ('Vacío', ' '), ('Géneros', 'Plataformas\nAcción')],
      enlaces: {'IGDB': 'https://example.com/j/1', 'RAWG': ''},
      imagen: 'https://example.com/c.jpg',
      etiquetaImagen: 'Carátula',
      descripcion: 'Un juego inventado.',
      etiquetaDescripcion: 'Descripción',
    );
    expect(
      n,
      'Plataforma: Super Nintendo\nAño: 1992\nGéneros: Plataformas · Acción\n'
      'Página en IGDB: https://example.com/j/1\nCarátula: https://example.com/c.jpg\n\nDescripción:\nUn juego inventado.',
    );
    expect(imagenDeNotas(n), 'https://example.com/c.jpg');
    expect(imagenDeNotas('Front cover: https://example.com/p.jpg'), 'https://example.com/p.jpg');
    expect(imagenDeNotas('Sin imagen'), '');
  });

  test('crear: grupos de la ruta (y reutilizarlos), notas, código de barras y un solo paso de deshacer', () async {
    final c = await Catalogo.abrir(p.join(dir.path, 'Prueba.tteca'));
    addTearDown(c.cerrar);
    const o = ObjetoFisico(
      nombre: 'Aventura Inventada (Super Nintendo, 1993)',
      soporte: soporteJuego,
      notas: 'Plataforma: Super Nintendo',
      codigoBarras: '0012345678905',
      grupo: ['Juegos', 'Super Nintendo'],
    );
    final r = await crearObjeto(c, o, rutaGrupo: o.grupo);
    expect(r.donde, 'Juegos › Super Nintendo');
    final u = c.unidades().singleWhere((x) => x.id == r.id);
    expect(u.tipoSoporte, soporteJuego);
    expect(u.descripcion, 'Plataforma: Super Nintendo');
    expect(u.codigoBarras, '0012345678905');
    expect(u.archivos, 0);
    expect(esObjetoFisico(u), isTrue);
    expect(nombreSoporte(soporteJuego), 'Juego');
    expect(nombreSoporte(soporteLibro), 'Libro o revista');

    // El segundo va al mismo grupo (no se crea otro «Juegos»).
    final r2 = await crearObjeto(
      c,
      const ObjetoFisico(nombre: 'Otra', soporte: soporteJuego),
      rutaGrupo: o.grupo,
    );
    expect(c.grupos().where((g) => g.nombre == 'Juegos'), hasLength(1));
    expect(c.grupos().where((g) => g.nombre == 'Super Nintendo'), hasLength(1));
    expect(r2.donde, r.donde);

    // Deshacer el segundo no quita el primero; deshacer el primero quita también los grupos creados con él.
    await c.deshacer();
    expect(c.unidades().map((x) => x.nombre), ['Aventura Inventada (Super Nintendo, 1993)']);
    await c.deshacer();
    expect(c.unidades(), isEmpty);
    expect(c.grupos(), isEmpty);
  });

  testWidgets('ventana: catálogo y grupo propuesto, y «¿Añadir otro?»', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    bool? resultado = false;
    var terminado = false;
    const o = ObjetoFisico(
      nombre: 'Libro Inventado - Autora Ficticia (1999)',
      soporte: soporteLibro,
      notas: 'Editorial: Ficticia',
      codigoBarras: '9788400000007',
      grupo: ['Libros'],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () async {
                resultado = await anadirObjetoAlCatalogo(ctx, e, o);
                terminado = true;
              },
              child: const Text('añadir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('añadir'));
    await tester.pumpAndSettle();
    expect(find.text('Añadir al catálogo'), findsOneWidget);
    expect(find.text('Libros (nuevo)'), findsOneWidget);
    expect(find.text('Código de barras: 9788400000007'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Se ha añadido «Libro Inventado - Autora Ficticia (1999)» a «Prueba › Libros»'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('anadir-otro')));
    await tester.pumpAndSettle();
    expect(terminado, isTrue);
    expect(resultado, isTrue);
    final u = e.sesion.unidades.single;
    expect(u.tipoSoporte, soporteLibro);
    expect(e.sesion.grupos.single.nombre, 'Libros');
    expect(e.catalogo!.cambiosSinGuardar, isTrue);

    // El siguiente: «Libros» ya existe (sin «(nuevo)») y «Terminar» devuelve false.
    terminado = false;
    await tester.tap(find.text('añadir'));
    await tester.pumpAndSettle();
    expect(find.text('Libros (nuevo)'), findsNothing);
    expect(find.text('Libros'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('terminar-anadir')));
    await tester.pumpAndSettle();
    expect(terminado, isTrue);
    expect(resultado, isFalse);
    expect(e.sesion.unidades, hasLength(2));
    expect(e.sesion.grupos, hasLength(1));
  });

  testWidgets('móvil en vertical (A55): textos enteros, catálogo a la vista con uno solo y «Abrir otro catálogo…»', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Muestra CD Bank p605.tteca')));
    const o = ObjetoFisico(
      nombre: 'Super Mario World (Super Nintendo, 1992)',
      soporte: soporteJuego,
      grupo: ['Juegos', 'Super Nintendo'],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(onPressed: () => anadirObjetoAlCatalogo(ctx, e, o), child: const Text('añadir')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('añadir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // El grupo propuesto, entero (antes «Juegos › Super Nintendo (nue…»).
    final grupo = find.text('Juegos › Super Nintendo (nuevo)');
    expect(grupo, findsOneWidget);
    expect(tester.renderObject<RenderParagraph>(grupo).didExceedMaxLines, isFalse);
    // El nombre entero, en varias líneas si hace falta.
    final nombre = tester.widget<TextField>(find.byKey(const ValueKey('nombre-objeto')));
    expect(nombre.maxLines, greaterThan(1));
    // El catálogo a la vista aunque solo haya uno, con las opciones para abrir otro o crear uno.
    expect(find.text('Muestra CD Bank p605'), findsOneWidget);
    await tester.tap(find.text('Muestra CD Bank p605'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir otro catálogo…'), findsOneWidget);
    expect(find.text('Catálogo nuevo…'), findsOneWidget);
  });

  testWidgets('menú «Añadir disco, película, libro o juego…»: elegir qué y añadir en ese grupo', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Prueba.tteca')));
    final estanteria = e.catalogo!.crearGrupo('Estantería');
    e.recargarSesion(e.sesion);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => anadirArticulo(ctx, e, grupo: estanteria),
                  child: const Text('menú'),
                ),
                TextButton(
                  onPressed: () => anadirObjetoAlCatalogo(
                    ctx,
                    e,
                    const ObjetoFisico(nombre: 'Juego', soporte: soporteJuego, grupo: ['Juegos', 'NES']),
                  ),
                  child: const Text('añadir'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('menú'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué quieres añadir?'), findsOneWidget);
    for (final t in TipoArticulo.values) {
      expect(find.byKey(ValueKey('articulo-${t.name}')), findsOneWidget);
    }
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Pedido desde el menú del grupo: la ventana de añadir trae ese grupo en vez del propuesto.
    destinoPedido = (c: e.catalogo!, grupo: estanteria);
    addTearDown(() => destinoPedido = null);
    await tester.tap(find.text('añadir'));
    await tester.pumpAndSettle();
    expect(find.text('Estantería'), findsWidgets);
    // «Abrir otro catálogo…» cancelado: siguen el catálogo y el grupo pedido (volvía al propuesto: A55, APK 31).
    FileSelectorPlatform.instance = _SinElegir();
    await tester.tap(find.text('Prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir otro catálogo…').last);
    await tester.pumpAndSettle();
    expect(find.text('Prueba'), findsOneWidget);
    expect(find.text('Estantería'), findsWidgets);
    expect(find.text('Juegos › NES (nuevo)'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
    await tester.pumpAndSettle();
    expect(e.unidadesDeGrupo(estanteria).single.nombre, 'Juego');
    expect(e.sesion.grupos.map((g) => g.nombre), ['Estantería']);
  });

  testWidgets('película: formato elegido en el grupo y en las notas, y «¿Añadir otra?»', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.runAsync(() => e.abrir(p.join(dir.path, 'Pelis.tteca')));
    bool? resultado;
    final o = ObjetoFisico(
      nombre: 'Película Inventada (2001)',
      soporte: soportePelicula,
      notas: 'Dirección: Directora Ficticia\nPóster: https://image.tmdb.org/t/p/w500/x.jpg',
      codigoBarras: '8400000000001',
      grupo: const ['Películas'],
      formatos: formatosPelicula,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () async => resultado = await anadirObjetoAlCatalogo(ctx, e, o),
              child: const Text('añadir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('añadir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('«Película»'), findsOneWidget);
    expect(find.text('Películas › DVD (nuevo)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('formato-objeto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blu-ray').last);
    await tester.pumpAndSettle();
    expect(find.text('Películas › Blu-ray (nuevo)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
    await tester.pumpAndSettle();
    expect(find.textContaining('a «Pelis › Películas › Blu-ray». ¿Quieres añadir otra?'), findsOneWidget);
    expect(find.text('Añadir otra película'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('anadir-otro')));
    await tester.pumpAndSettle();
    expect(resultado, isTrue);
    final u = e.sesion.unidades.single;
    expect(u.tipoSoporte, soportePelicula);
    expect(esObjetoFisico(u), isTrue);
    expect(u.descripcion.split('\n').first, 'Formato: Blu-ray');
    expect(imagenDeNotas(u.descripcion), 'https://image.tmdb.org/t/p/w500/x.jpg');

    // La siguiente recuerda el formato; con «Otro», solo «Películas» y sin línea de formato.
    await tester.tap(find.text('añadir'));
    await tester.pumpAndSettle();
    expect(find.text('Películas › Blu-ray'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('formato-objeto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Otro').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('anadir-objeto')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('terminar-anadir')));
    await tester.pumpAndSettle();
    expect(resultado, isFalse);
    final segunda = e.sesion.unidades.firstWhere((x) => x.id != u.id);
    expect(segunda.descripcion.startsWith('Formato:'), isFalse);
    expect(e.rutaUnidad(segunda.id), isNotEmpty);
    expect(e.sesion.grupos.map((g) => g.nombre).toSet(), {'Películas', 'Blu-ray'});
    e.cerrarTodos();
  });

  Volumen volumen(String raiz, String serie, int soporte, {String etiqueta = ''}) =>
      Volumen.desdeJson({'root': raiz, 'serial': serie, 'label': etiqueta, 'media_type': soporte, 'capacity': 1000});

  testWidgets('«¿Añadir otra?»: elegir la siguiente unidad conectada', (tester) async {
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    e.conectadas.lista = [UnidadConectada('/media/USB2', volumen('/media/USB2', 'AB12', 3, etiqueta: 'UNIDAD2'), null)];
    String? elegida = 'nada';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () async => elegida = await showDialog<String>(
                context: ctx,
                builder: (_) => DialogoAnadirOtra(estado: e, que: '«UNIDAD1»'),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Se ha añadido «UNIDAD1»'), findsOneWidget);
    expect(find.textContaining('UNIDAD2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('otra-/media/USB2')));
    await tester.pumpAndSettle();
    expect(elegida, '/media/USB2');
  });

  testWidgets('«¿Añadir otra?»: al sacar una unidad la ventana no encoge', (tester) async {
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    void poner(List<UnidadConectada> l) {
      e.conectadas.lista = l;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      e.conectadas.notifyListeners();
    }

    final usb1 = UnidadConectada('/media/USB1', volumen('/media/USB1', 'AA11', 3, etiqueta: 'UNIDAD1'), null);
    final usb2 = UnidadConectada('/media/USB2', volumen('/media/USB2', 'AB12', 3, etiqueta: 'UNIDAD2'), null);
    poner([usb1, usb2]);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<String>(
                context: ctx,
                builder: (_) => DialogoAnadirOtra(estado: e, que: '«X»'),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    final caja = find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first;
    final antes = tester.getRect(caja);
    poner([usb1]);
    await tester.pumpAndSettle();
    expect(find.textContaining('UNIDAD2'), findsNothing);
    expect(tester.getRect(caja), antes);
    poner([usb1, usb2]);
    await tester.pumpAndSettle();
    expect(tester.getRect(caja), antes);
  });

  testWidgets('«¿Añadir otra?» con un lector: espera al siguiente disco y lo da solo', (tester) async {
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    Lector lector(int pistas) =>
        Lector.desdeJson({'root': '/dev/cd', 'media': pistas > 0, 'audio_tracks': pistas, 'audio_ms': pistas * 1000});
    void poner(List<UnidadConectada> l) {
      e.conectadas.lista = l;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      e.conectadas.notifyListeners();
    }

    poner([UnidadConectada('/dev/cd', volumen('/dev/cd', '', 5), lector(10))]);
    String? elegida = 'nada';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () async => elegida = await showDialog<String>(
                context: ctx,
                builder: (_) => DialogoAnadirOtra(estado: e, que: '«Disco 1»', raizLector: '/dev/cd'),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('esperando-disco')), findsOneWidget);
    // Con lector también salen las demás unidades conectadas (sin el propio lector): se elige sin la ventana de
    // carpetas de Windows (portable n278).
    poner([
      UnidadConectada('/dev/cd', volumen('/dev/cd', '', 5), lector(10)),
      UnidadConectada('/media/USB1', volumen('/media/USB1', 'AA11', 3, etiqueta: 'UNIDAD1'), null),
    ]);
    await tester.pump();
    expect(find.byKey(const ValueKey('otra-/media/USB1')), findsOneWidget);
    expect(find.byKey(const ValueKey('otra-/dev/cd')), findsNothing);
    expect(find.text('Otra carpeta…'), findsOneWidget);
    // El mismo disco: sigue esperando. Sin disco y luego otro: lo da.
    poner([UnidadConectada('/dev/cd', volumen('/dev/cd', '', 5), lector(10))]);
    await tester.pump();
    expect(elegida, 'nada');
    // El lector se desconecta y vuelve con el mismo disco (falta de corriente): no se lee otra vez.
    poner([]);
    await tester.pump();
    poner([UnidadConectada('/dev/cd', volumen('/dev/cd', '', 5), lector(10))]);
    await tester.pump();
    expect(elegida, 'nada');
    poner([UnidadConectada('/dev/cd', null, lector(0))]);
    await tester.pump();
    expect(elegida, 'nada');
    poner([UnidadConectada('/dev/cd', volumen('/dev/cd', '', 5), lector(12))]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(elegida, '/dev/cd');
  });

  test('unidad conectada que contiene una ruta', () {
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    e.conectadas.lista = [
      UnidadConectada('/media', volumen('/media', '1', 4), null),
      UnidadConectada('/media/USB', volumen('/media/USB', '2', 3), null),
    ];
    expect(conectadaDe(e, '/media/USB/Fotos')?.raiz, '/media/USB');
    expect(conectadaDe(e, '/media/USB')?.raiz, '/media/USB');
    expect(conectadaDe(e, '/media/Otra')?.raiz, '/media');
    expect(conectadaDe(e, '/home'), isNull);
  });
}
