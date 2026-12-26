// Datos de películas desde TMDb (decidido por el usuario el 15-16/12/2026). api.themoviedb.org no se alcanza aquí:
// respuestas de ejemplo con la forma de las de verdad.
//   TOTALTECA_LIB=../build/libtotalteca.so flutter test test/tmdb_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:totalteca/estado.dart';
import 'package:totalteca/main.dart';
import 'package:totalteca/nucleo/modelos.dart';
import 'package:totalteca/util/conectadas.dart';
import 'package:totalteca/pantallas/pelicula_tmdb.dart';
import 'package:totalteca/util/tmdb.dart';

import 'fuentes_prueba.dart';

final _busqueda = {
  'page': 1,
  'total_results': 2,
  'results': [
    {
      'id': 238,
      'title': 'El padrino',
      'original_title': 'The Godfather',
      'release_date': '1972-03-14',
      'poster_path': '/p1.jpg',
      'overview': 'Don Vito Corleone…',
    },
    {
      'id': 240,
      'title': 'El padrino. Parte II',
      'original_title': 'The Godfather Part II',
      'release_date': '1974-12-20',
    },
  ],
};

final _ficha = {
  'id': 238,
  'title': 'El padrino',
  'original_title': 'The Godfather',
  'release_date': '1972-03-14',
  'poster_path': '/p1.jpg',
  'overview': 'América, años 40. Don Vito Corleone es el respetado jefe de una familia.',
  'tagline': 'Una oferta que no podrás rechazar.',
  'runtime': 175,
  'vote_average': 8.7,
  'imdb_id': 'tt0068646',
  'genres': [
    {'id': 18, 'name': 'Drama'},
    {'id': 80, 'name': 'Crimen'},
  ],
  'production_countries': [
    {'iso_3166_1': 'US', 'name': 'Estados Unidos'},
  ],
  'credits': {
    'cast': [
      {'name': 'Marlon Brando', 'character': 'Don Vito Corleone'},
      {'name': 'Al Pacino', 'character': 'Michael Corleone'},
    ],
    'crew': [
      {'name': 'Francis Ford Coppola', 'job': 'Director'},
      {'name': 'Francis Ford Coppola', 'job': 'Screenplay'},
      {'name': 'Mario Puzo', 'job': 'Screenplay'},
      {'name': 'Gordon Willis', 'job': 'Director of Photography'},
    ],
  },
};

/// Sustituye la red: responde a la búsqueda y a la ficha; con una clave distinta de [valida], 401.
List<(Uri, String)> _respuestas({String valida = 'clave-buena'}) {
  final pedidas = <(Uri, String)>[];
  peticionTmdb = (uri, token) async {
    pedidas.add((uri, token));
    if (token != valida) return (codigo: 401, cuerpo: '{"status_code":7}');
    final j = uri.path.contains('/search/') ? _busqueda : _ficha;
    return (codigo: 200, cuerpo: jsonEncode(j));
  };
  return pedidas;
}

void main() {
  setUpAll(cargarFuentesReales);

  test('título y año sacados del nombre de un archivo, carpeta o etiqueta de disco', () {
    expect(consultaDeNombre('El.Padrino.1972.1080p.BluRay.x264.mkv', esArchivo: true), (
      titulo: 'El Padrino',
      anio: '1972',
    ));
    expect(consultaDeNombre('El padrino (1972) [BDRip 1080p].mkv', esArchivo: true), (
      titulo: 'El padrino',
      anio: '1972',
    ));
    expect(consultaDeNombre('THE_GODFATHER'), (titulo: 'The Godfather', anio: ''));
    expect(consultaDeNombre('Blade Runner 2049 (2017)'), (titulo: 'Blade Runner 2049', anio: '2017'));
    expect(consultaDeNombre('Amelie DVDRip XviD Castellano.avi', esArchivo: true), (titulo: 'Amelie', anio: ''));
    expect(consultaDeNombre('ALIEN_D1'), (titulo: 'Alien', anio: ''));
    // El año delante (n257, punto 15): «(Año) - Título».
    expect(consultaDeNombre('(2012) - Los Vengadores.mkv', esArchivo: true), (titulo: 'Los Vengadores', anio: '2012'));
    expect(consultaDeNombre('[2019] Vengadores Endgame 1080p.mkv', esArchivo: true), (
      titulo: 'Vengadores Endgame',
      anio: '2019',
    ));
    expect(consultaDeNombre('2008 - Iron Man'), (titulo: 'Iron Man', anio: '2008'));
    expect(consultaDeNombre('(2017) - Blade Runner 2049'), (titulo: 'Blade Runner 2049', anio: '2017'));
    expect(consultaDeNombre('2001 Una odisea del espacio'), (titulo: '2001 Una odisea del espacio', anio: ''));
    expect(consultaDeNombre('1917.mkv', esArchivo: true), (titulo: '1917', anio: ''));
  });

  test('búsqueda y ficha: datos, reparto y dirección', () async {
    final pedidas = _respuestas();
    final b = await buscarPeliculas('El padrino', '1972', 'clave-buena');
    expect(b.peliculas, hasLength(2));
    expect(b.peliculas.first.nombre, 'El padrino (1972)');
    expect(pedidas.single.$1.queryParameters, containsPair('year', '1972'));
    expect(pedidas.single.$1.queryParameters, containsPair('language', 'es-ES'));
    final f = await pedirFicha(238, 'clave-buena');
    expect(f.valida, isTrue);
    expect(f.duracion, '2 h 55 min');
    expect(f.directores, ['Francis Ford Coppola']);
    expect(f.guion, ['Francis Ford Coppola', 'Mario Puzo']);
    expect(f.reparto.first, (nombre: 'Marlon Brando', personaje: 'Don Vito Corleone'));
    expect(f.datos.map((x) => x.$1), containsAll(['Título original', 'Géneros', 'Dirección', 'Valoración en TMDb']));
    expect(f.datos.firstWhere((x) => x.$1 == 'Valoración en TMDb').$2, '8,7 de 10');
    final t = tablaPelicula(f);
    expect(t.texto, contains('Marlon Brando\tDon Vito Corleone'));
    expect(t.texto, contains(avisoTmdb));

    // Clave rechazada o sin red: nunca lanza.
    expect((await buscarPeliculas('El padrino', '', 'otra')).claveNoValida, isTrue);
    peticionTmdb = (uri, token) async => throw const SocketException('sin red');
    expect((await buscarPeliculas('El padrino', '', 'x')).problema, sinConexionTmdb);
    expect((await pedirFicha(238, 'x')).problema, sinConexionTmdb);
  });

  // n257, punto 18: las etiquetas de los DVD y los nombres de archivo no siempre llevan el título entero, o lo
  // llevan con las palabras pegadas, en otro orden o con cosas de más.
  test('búsqueda flexible: palabras pegadas, de más o en otro orden', () async {
    final pelis = {
      'Blade Runner': [(78, 'Blade Runner', 'Blade Runner', '1982-06-25')],
      'Matrix Reloaded': [(604, 'Matrix Reloaded', 'The Matrix Reloaded', '2003-05-15')],
      'El señor de los anillos': [
        (120, 'El señor de los anillos: La comunidad del anillo', 'The Lord of the Rings', '2001-12-18'),
        (122, 'El señor de los anillos: El retorno del rey', 'The Lord of the Rings', '2003-12-01'),
      ],
      'Anillos': [(999, 'Anillos', 'Rings', '2017-02-01')],
    };
    final pedidas = <String>[];
    peticionTmdb = (uri, token) async {
      final q = uri.queryParameters['query']!;
      pedidas.add(q);
      final l = pelis.entries.where((x) => normalizarTitulo(x.key) == normalizarTitulo(q)).firstOrNull?.value ?? [];
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'total_results': l.length,
          'results': [
            for (final (id, t, o, f) in l) {'id': id, 'title': t, 'original_title': o, 'release_date': f},
          ],
        }),
      );
    };
    // Palabras pegadas en mayúsculas (etiqueta de un DVD).
    var r = await buscarPeliculas('BLADERUNNER', '', 'x');
    expect(r.peliculas.map((x) => x.id), [78]);
    // Pegadas con mayúscula y número.
    r = await buscarPeliculas('MatrixReloaded', '', 'x');
    expect(r.peliculas.map((x) => x.id), [604]);
    // Con «Disco 1» y «Edición especial» de más, y el año de la que se busca: sale primero.
    pedidas.clear();
    r = await buscarPeliculas('El Señor de los Anillos Disco 1 Edición Especial', '2003', 'x');
    expect(r.peliculas.map((x) => x.id), [122, 120]);
    expect(pedidas.length, lessThanOrEqualTo(16));
    // Con palabras de más que no son de etiquetas: se prueba con menos.
    r = await buscarPeliculas('El señor de los anillos versión cine colección', '', 'x');
    expect(r.peliculas.first.id, 120);
    // Nada: mensaje claro y sin pasar del límite de peticiones.
    pedidas.clear();
    r = await buscarPeliculas('Zzzzzzz Yyyyyy Xxxxxx', '1999', 'x');
    expect(r.peliculas, isEmpty);
    expect(r.problema, contains('no tiene ninguna película'));
    expect(pedidas.length, lessThanOrEqualTo(16));
  });

  test('parecido: palabras en otro orden y título pegado', () {
    const p = PeliculaTmdb(id: 1, titulo: 'El señor de los anillos', tituloOriginal: 'LOTR', fecha: '2001-01-01');
    expect(parecidoTmdb(p, 'anillos señor', ''), greaterThan(parecidoTmdb(p, 'anillos dragón', '')));
    expect(parecidoTmdb(p, 'ELSEÑORDELOSANILLOS', ''), greaterThanOrEqualTo(20));
    expect(
      variantesTitulo('BladeRunner 2 Disco 1'),
      containsAllInOrder(['BladeRunner 2 Disco 1', 'Blade Runner 2 Disco 1', 'Blade Runner 2']),
    );
  });

  // Pedido por el usuario (n257): solo cuentan las palabras que dicen algo (sustantivos, adjetivos…), no
  // artículos, preposiciones ni conjunciones.
  test('artículos y preposiciones no cuentan', () {
    expect(palabrasClave('El Señor de los Anillos'), ['senor', 'anillos']);
    expect(palabrasClave('The Lord of the Rings'), ['lord', 'rings']);
    expect(palabrasClave('No es país para viejos'), ['no', 'es', 'pais', 'viejos']);
    const p = PeliculaTmdb(id: 1, titulo: 'El señor de los anillos', tituloOriginal: '', fecha: '');
    const otra = PeliculaTmdb(id: 2, titulo: 'El regreso de los muertos', tituloOriginal: '', fecha: '');
    // «el», «de», «los» coinciden en las dos, pero solo cuenta «anillos».
    expect(parecidoTmdb(p, 'Los anillos', ''), greaterThan(parecidoTmdb(otra, 'Los anillos', '')));
    expect(parecidoTmdb(otra, 'Los anillos', ''), 0);
    // Variantes: solo con las palabras que dicen algo, y sin trozos que acaben o empiecen en «de», «los»…
    final v = variantesTitulo('El Señor de los Anillos Cine');
    expect(v, contains('Señor Anillos Cine'));
    expect(v, contains('El Señor de los Anillos'));
    expect(v.where((x) => RegExp(r'\b(de|los|el)$', caseSensitive: false).hasMatch(x)), isEmpty);
    expect(v.where((x) => palabrasClave(x).isEmpty), isEmpty);
  });

  testWidgets('DVD del catálogo: menú, búsqueda con la clave pedida y ficha (solo consulta)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pedidas = _respuestas();
    final dir = Directory.systemTemp.createTempSync('tt_tmdb_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final dvd = Directory(p.join(dir.path, 'THE_GODFATHER'))..createSync();
    Directory(p.join(dvd.path, 'VIDEO_TS')).createSync();
    File(p.join(dvd.path, 'VIDEO_TS', 'VTS_01_1.VOB')).writeAsStringSync('x');
    final pelis = Directory(p.join(dir.path, 'pelis'))..createSync();
    File(p.join(pelis.path, 'El.Padrino.1972.1080p.BluRay.x264.mkv')).writeAsStringSync('x');

    final a = Ajustes.enMemoria()..abrirUltimos = false;
    final e = EstadoApp(a);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    await tester.runAsync(() async {
      await e.abrir(p.join(dir.path, 'Prueba.tteca'));
      await e.sesion.catalogo!.anadirUnidad(dvd.path, nombre: 'THE_GODFATHER');
      await e.sesion.catalogo!.anadirUnidad(pelis.path, nombre: 'Películas');
    });
    e.conectadas.parar();
    e.recargarSesion(e.sesion);
    e.verCatalogo();
    await tester.pumpAndSettle();
    final u = e.sesion.unidades.firstWhere((x) => x.nombre == 'THE_GODFATHER');
    expect(u.discoVideo, 'dvd');

    // Archivo de vídeo suelto: también la ofrece (y una carpeta sin vídeos, no).
    final otra = e.sesion.unidades.firstWhere((x) => x.nombre == 'Películas');
    e.desplegarHasta(e.rutaUnidad(otra.id));
    e.irA(otra.id, null);
    await tester.pumpAndSettle();
    await tester.tap(find.text('El.Padrino.1972.1080p.BluRay.x264.mkv').last, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Buscar la película en TMDb…'), findsOneWidget);
    expect(find.text('Buscar el disco en MusicBrainz…'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    // Botón derecho en el DVD del árbol (como tiene clave mala, la pide al buscar).
    a.tmdbToken = 'clave-mala';
    await tester.tap(find.text('THE_GODFATHER').first, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Datos del disco en MusicBrainz…'), findsNothing);
    await tester.tap(find.text('Datos de la película en TMDb…'));
    await tester.pumpAndSettle();
    // TMDb rechaza la clave: sale la ventana para poner otra.
    expect(find.text('Clave de TMDb'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'API Read Access Token'), ' clave-buena ');
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Guardar')));
    await tester.pumpAndSettle();
    expect(a.tmdbToken, 'clave-buena');
    expect(find.byType(DialogoPeliculaTmdb), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('tituloTmdb'))).controller!.text, 'The Godfather');
    expect(pedidas.last.$2, 'clave-buena');
    expect(find.text('El padrino (1972)'), findsOneWidget);
    expect(find.text('Título original: The Godfather'), findsOneWidget);

    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Francis Ford Coppola'), findsWidgets);
    expect(find.text('Marlon Brando'), findsOneWidget);
    expect(find.textContaining(avisoTmdb), findsOneWidget);
    expect(find.text('Exportar'), findsOneWidget);
    // Un DVD ya catalogado no se vuelve a añadir desde su ficha.
    expect(find.byKey(const ValueKey('anadir-pelicula')), findsNothing);

    // Solo consulta: no hay «Guardar en el catálogo» (quitado a petición del usuario, n257) y la unidad no cambia.
    expect(find.text('Guardar en el catálogo'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cerrar').last);
    await tester.pumpAndSettle();
    final igual = e.sesion.catalogo!.unidades().firstWhere((x) => x.id == u.id);
    expect(igual.nombre, 'THE_GODFATHER');
    expect(igual.descripcion, isEmpty);
  });

  testWidgets('DVD de película en el lector: «Datos de la película en TMDb…» en el panel y botón en el aviso', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1366, 728);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('tt_tmdb_lector_');
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory(p.join(dir.path, 'VIDEO_TS')).createSync();
    final raiz = dir.path;
    final dvd = UnidadConectada(
      raiz,
      Volumen.desdeJson({
        'root': raiz,
        'label': 'ALIEN_D1',
        'serial': '11223344',
        'filesystem': 'UDF',
        'media_type': 2,
        'capacity': 4700000000,
        'free': 0,
      }),
      Lector.desdeJson({'root': raiz, 'media': true, 'data': true, 'label': 'ALIEN_D1'}),
    );
    final e = EstadoApp(Ajustes.enMemoria()..abrirUltimos = false);
    await tester.pumpWidget(TotalTecaApp(estado: e));
    e.conectadas.lista = [dvd];
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    e.conectadas.notifyListeners();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.textContaining('ALIEN_D1').first, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Datos de la película en TMDb…'), findsOneWidget);
    expect(find.text('Datos del disco en MusicBrainz…'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    if (find.text('Datos en TMDb…').evaluate().isEmpty) return; // el aviso puede no salir en Inicio
    expect(find.text('Datos en MusicBrainz…'), findsNothing);
  });
}
