// Datos de juegos: plataformas, nombres de ROM y búsqueda en cadena en ScreenScraper, IGDB, TheGamesDB, RAWG y la
// Biblioteca Nacional. Webs simuladas (con datos inventados), con el formato de su documentación.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:totalteca/util/cache_juegos.dart';
import 'package:totalteca/util/codigo_producto.dart';
import 'package:totalteca/util/juegos.dart';
import 'package:totalteca/util/nombres_arcade.dart';
import 'package:totalteca/util/libros.dart';
import 'package:totalteca/util/tmdb.dart' show normalizarTitulo;

const _vacioBne = '<searchRetrieveResponse><records></records></searchRetrieveResponse>';

const _todas = ClavesJuegos(
  ssDevId: 'dev',
  ssDevClave: 'devclave',
  igdbId: 'id',
  igdbSecreto: 'secreto',
  tgdbClave: 'tgdb',
  rawgClave: 'rawg',
);

String _fichaBneJuego() =>
    '<searchRetrieveResponse><records><record><recordData><record><leader>00000cmm a2200000 i 4500</leader>'
    '<datafield tag="017"><subfield code="a">M 12345-2003</subfield></datafield>'
    '<datafield tag="245"><subfield code="a">Aventura inventada /</subfield></datafield>'
    '<datafield tag="264"><subfield code="b">Editora Ficticia,</subfield><subfield code="c">2003</subfield></datafield>'
    '<datafield tag="538"><subfield code="a">Requisitos del sistema: PlayStation 2</subfield></datafield>'
    '</record></recordData></record></records></searchRetrieveResponse>';

Map<String, dynamic> _ssJuego(String nombre, String sistema) => {
  'id': '77',
  'noms': [
    {'region': 'us', 'text': '$nombre (US)'},
    {'region': 'eu', 'text': nombre},
  ],
  'systeme': {'id': '1', 'text': sistema},
  'editeur': {'text': 'Editora Ficticia'},
  'developpeur': {'text': 'Estudio Inventado'},
  'joueurs': {'text': '1-2'},
  'dates': [
    {'region': 'eu', 'text': '1993-05-01'},
  ],
  'synopsis': [
    {'langue': 'en', 'text': 'English text'},
    {'langue': 'es', 'text': 'Texto en castellano'},
  ],
  'genres': [
    {
      'noms': [
        {'langue': 'es', 'text': 'Plataformas'},
      ],
    },
  ],
  'medias': [
    {'type': 'ss', 'region': 'eu', 'url': 'https://x/ss.png'},
    {'type': 'box-2D', 'region': 'us', 'url': 'https://x/us.png'},
    {'type': 'box-2D', 'region': 'eu', 'url': 'https://x/eu.png'},
  ],
};

void main() {
  test('placas de recreativa: «Gaelco», «CPS-2», «Naomi» son arcade; las consolas no (P605 con la APK 26)', () {
    for (final t in ['Gaelco', 'CPS-2', 'Capcom Play System 3', 'Naomi', 'Sega System 16', 'Neo-Geo MVS', 'Taito']) {
      expect(esPlacaArcade(t), isTrue, reason: t);
    }
    for (final t in ['Super Nintendo', 'Mega Drive', 'PlayStation', 'Neo-Geo', 'Game Boy']) {
      expect(esPlacaArcade(t), isFalse, reason: t);
    }
  });

  late List<Uri> pedidas;
  setUp(() {
    pedidas = [];
    ponerNombresArcade({});
    olvidarProductos();
    olvidarTokenIgdb();
    peticionLibros = (uri) async => (codigo: 200, cuerpo: _vacioBne);
    peticionProducto = (uri, cab) async => (codigo: 404, cuerpo: '');
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      return (codigo: 404, cuerpo: '');
    };
  });

  test('plataformas por el texto y por la extensión', () {
    expect(plataformaDeTexto('Sony PlayStation 2')?.nombre, 'PlayStation 2');
    expect(plataformaDeTexto('PS2')?.nombre, 'PlayStation 2');
    expect(plataformaDeTexto('Nintendo Wii')?.nombre, 'Wii');
    // Un juego de varias plataformas se añade con la consola buscada, o con la primera.
    const varias = 'Arcade, Linux, Wii, Mega Drive, Android, PC, iOS, Mac';
    expect(plataformaParaAnadir(varias, 'Mega Drive'), 'Mega Drive');
    expect(plataformaParaAnadir(varias, 'Sega Genesis'), 'Mega Drive');
    expect(plataformaParaAnadir(varias, ''), 'Arcade');
    expect(plataformaParaAnadir(varias, 'PlayStation 2'), 'Arcade');
    expect(plataformaParaAnadir('Super Nintendo', ''), 'Super Nintendo');
    expect(plataformaParaAnadir('', 'Mega Drive'), '');
    expect(plataformaDeTexto('Nintendo Wii U')?.nombre, 'Wii U');
    expect(plataformaDeTexto('Sega Genesis')?.nombre, 'Mega Drive');
    expect(plataformaDeTexto('Megadrive')?.nombre, 'Mega Drive');
    expect(plataformaDeTexto('Xbox Series X|S')?.nombre, 'Xbox Series X|S');
    expect(plataformaDeTexto('Game Boy Advance')?.nombre, 'Game Boy Advance');
    expect(plataformaDeTexto('Un juego cualquiera'), isNull);
    expect(plataformaDeExtension('.sfc')?.nombre, 'Super Nintendo');
    expect(plataformaDeExtension('GBA')?.nombre, 'Game Boy Advance');
    expect(plataformaDeExtension('iso'), isNull);
    expect(esExtensionJuego('nes'), isTrue);
    expect(esExtensionJuego('mp3'), isFalse);
  });

  test('título, consola y región del nombre de una ROM', () {
    final c = consultaJuegoDeNombre(
      'Legend of Zelda, The - A Link to the Past (Europe) (Rev 1) [!].sfc',
      esArchivo: true,
    );
    expect(c.titulo, 'The Legend of Zelda - A Link to the Past');
    expect(c.plataforma, 'Super Nintendo');
    expect(c.region, 'Europa');
    final d = consultaJuegoDeNombre('Aventura Inventada (Spain) (Disc 1)');
    expect(d.titulo, 'Aventura Inventada');
    expect(d.region, 'España');
    expect(consultaJuegoDeNombre('Juegos de PS2').plataforma, 'PlayStation 2');
  });

  test('limpiar el nombre de un producto de juego', () {
    expect(limpiarTituloJuego('Aventura Inventada (Nintendo Wii) PAL'), 'Aventura Inventada');
    expect(limpiarTituloJuego('Sony PlayStation 2 Aventura Inventada'), 'Aventura Inventada');
  });

  test('sin claves solo se pregunta a la BNE, y se dice qué bases no tienen clave', () async {
    peticionLibros = (uri) async => (codigo: 200, cuerpo: _fichaBneJuego());
    final r = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura inventada'), claves: const ClavesJuegos());
    expect(pedidas, isEmpty);
    expect(r.sinClave, {BaseJuegos.screenscraper, BaseJuegos.igdb, BaseJuegos.theGamesDb, BaseJuegos.rawg});
    expect(r.consultadas, {BaseJuegos.bne});
    expect(r.juegos.single.titulo, 'Aventura inventada');
    expect(r.juegos.single.plataforma, 'PlayStation 2');
    expect(r.juegos.single.editora, 'Editora Ficticia');
    expect(r.juegos.single.depositoLegal, 'M 12345-2003');
    expect(r.quedanBases, isFalse);
  });

  test('ScreenScraper: nombre de Europa, carátula 2D, sinopsis en castellano; se para ahí', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.path.endsWith('jeuRecherche.php')) {
        expect(uri.queryParameters['devid'], 'dev');
        expect(uri.queryParameters['softname'], 'TotalTeca');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'response': {
              'jeux': [_ssJuego('Aventura Inventada', 'Megadrive')],
            },
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura Inventada'), claves: _todas);
    expect(pedidas.length, 1);
    final j = r.juegos.single;
    expect(j.titulo, 'Aventura Inventada');
    expect(j.plataforma, 'Mega Drive');
    expect(j.portada, 'https://x/eu.png');
    expect(j.descripcion, 'Texto en castellano');
    expect(j.generos, ['Plataformas']);
    expect(j.anio, '1993');
    expect(j.enlaces[BaseJuegos.screenscraper], 'https://www.screenscraper.fr/gameinfos.php?gameid=77');
    expect(r.quedanBases, isTrue);
  });

  test('caché del aparato: la misma búsqueda no se vuelve a pedir, aunque cambie la clave', () async {
    final dir = Directory.systemTemp.createTempSync('cache-juegos');
    carpetaCacheJuegos = dir.path;
    addTearDown(() {
      carpetaCacheJuegos = null;
      dir.deleteSync(recursive: true);
    });
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.path.endsWith('jeuRecherche.php')) {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'response': {
              'jeux': [_ssJuego('Aventura Inventada', 'Megadrive')],
            },
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final a = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura Inventada'), claves: _todas);
    expect(pedidas.length, 1);
    final b = await buscarJuegos(
      const ConsultaJuego(titulo: 'Aventura Inventada'),
      claves: const ClavesJuegos(ssDevId: 'otro', ssDevClave: 'otra'),
    );
    expect(pedidas.length, 1, reason: 'sale de la caché');
    expect(b.juegos.single.titulo, a.juegos.single.titulo);
    // La clave de la caché no lleva las claves ni las cuentas.
    final k = claveCacheJuegos(pedidas.single);
    expect(k, isNot(contains('dev')));
    expect(k, contains('Aventura'));
    // Las carátulas también.
    guardarImagen('https://x/eu.png', Uint8List.fromList([1, 2, 3]));
    expect(imagenGuardada('https://x/eu.png'), [1, 2, 3]);
    expect(imagenGuardada('https://x/otra.png'), isNull);
  });

  test('por las huellas: ScreenScraper jeuInfos con CRC y consola; no se busca por título', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.path.endsWith('jeuInfos.php')) {
        expect(uri.queryParameters['crc'], 'ABCD1234');
        expect(uri.queryParameters['systemeid'], '4');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'response': {'jeu': _ssJuego('Aventura Inventada', 'Super Nintendo')},
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(
      const ConsultaJuego(titulo: 'aventura', plataforma: 'Super Nintendo', crc32: 'abcd1234', tamano: 1024),
      claves: _todas,
    );
    expect(r.porHuella, isTrue);
    expect(pedidas.length, 1);
    expect(r.juegos.single.plataforma, 'Super Nintendo');
  });

  test('IGDB: pide el permiso a Twitch, busca y ordena primero la consola buscada', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'id.twitch.tv') {
        return (codigo: 200, cuerpo: jsonEncode({'access_token': 'tok', 'expires_in': 5000}));
      }
      if (uri.host == 'api.igdb.com') {
        expect(cabeceras['Authorization'], 'Bearer tok');
        expect(cabeceras['Client-ID'], 'id');
        expect(cuerpo, contains('search "Aventura Inventada"'));
        return (
          codigo: 200,
          cuerpo: jsonEncode([
            {
              'name': 'Aventura Inventada',
              'platforms': [
                {'name': 'Xbox'},
              ],
              'first_release_date': 1072915200,
              'url': 'https://www.igdb.com/games/a',
            },
            {
              'name': 'Aventura Inventada',
              'platforms': [
                {'name': 'PlayStation 2'},
              ],
              'first_release_date': 1072915200,
              'cover': {'image_id': 'abc'},
              'involved_companies': [
                {
                  'company': {'name': 'Editora Ficticia'},
                  'publisher': true,
                  'developer': false,
                },
                {
                  'company': {'name': 'Estudio Inventado'},
                  'publisher': false,
                  'developer': true,
                },
              ],
              'genres': [
                {'name': 'Adventure'},
              ],
              'url': 'https://www.igdb.com/games/b',
            },
          ]),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(
      const ConsultaJuego(titulo: 'Aventura Inventada', plataforma: 'PS2'),
      claves: const ClavesJuegos(igdbId: 'id', igdbSecreto: 'secreto'),
    );
    expect(r.juegos.length, 2);
    final j = r.juegos.first;
    expect(j.plataforma, 'PlayStation 2');
    expect(j.fecha, '2004-01-01');
    expect(j.editora, 'Editora Ficticia');
    expect(j.desarrolladora, 'Estudio Inventado');
    expect(j.portada, 'https://images.igdb.com/igdb/image/upload/t_cover_big/abc.jpg');
    // El permiso se guarda: la segunda búsqueda no lo vuelve a pedir.
    pedidas.clear();
    await buscarJuegos(
      const ConsultaJuego(titulo: 'Otra'),
      claves: const ClavesJuegos(igdbId: 'id', igdbSecreto: 'secreto'),
    );
    expect(pedidas.where((u) => u.host == 'id.twitch.tv'), isEmpty);
  });

  test('TheGamesDB: consola y carátula de «include», géneros por número', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.path.contains('ByGameName')) {
        expect(uri.queryParameters['apikey'], 'tgdb');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'data': {
              'games': [
                {
                  'id': 5,
                  'game_title': 'Aventura Inventada',
                  'release_date': '2001-11-15',
                  'platform': 14,
                  'players': 2,
                  'overview': 'Texto',
                  'genres': [8],
                },
              ],
            },
            'include': {
              'boxart': {
                'base_url': {'medium': 'https://cdn/m/', 'original': 'https://cdn/o/'},
                'data': {
                  '5': [
                    {'side': 'back', 'filename': 'b.jpg'},
                    {'side': 'front', 'filename': 'f.jpg'},
                  ],
                },
              },
              'platform': {
                'data': {
                  '14': {'name': 'Microsoft Xbox'},
                },
              },
            },
          }),
        );
      }
      if (uri.path.endsWith('Genres')) {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'data': {
              'genres': {
                '8': {'id': 8, 'name': 'Shooter'},
              },
            },
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(
      const ConsultaJuego(titulo: 'Aventura Inventada'),
      claves: const ClavesJuegos(tgdbClave: 'tgdb'),
    );
    final j = r.juegos.single;
    expect(j.plataforma, 'Xbox');
    expect(j.portada, 'https://cdn/m/f.jpg');
    expect(j.portadaGrande, 'https://cdn/o/f.jpg');
    expect(j.jugadores, '2');
    expect(j.generos, ['Shooter']);
  });

  test('RAWG: lista y ficha completa al elegirlo', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.path == '/api/games') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'results': [
              {
                'name': 'Aventura Inventada',
                'slug': 'aventura-inventada',
                'released': '2010-03-02',
                'background_image': 'http://media/x.jpg',
                'platforms': [
                  {
                    'platform': {'name': 'PC'},
                  },
                ],
              },
            ],
          }),
        );
      }
      if (uri.path == '/api/games/aventura-inventada') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'name': 'Aventura Inventada',
            'slug': 'aventura-inventada',
            'description_raw': 'Descripción',
            'publishers': [
              {'name': 'Editora Ficticia'},
            ],
            'developers': [
              {'name': 'Estudio Inventado'},
            ],
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    const k = ClavesJuegos(rawgClave: 'rawg');
    final r = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura Inventada'), claves: k);
    final j = r.juegos.single;
    expect(j.portada, 'https://media/x.jpg');
    expect(j.descripcion, '');
    await completarJuego(j, claves: k);
    expect(j.descripcion, 'Descripción');
    expect(j.editora, 'Editora Ficticia');
    expect(j.desarrolladora, 'Estudio Inventado');
    expect(j.plataforma, 'PC');
  });

  test('clave rechazada y cupo: se dicen y se sigue con la siguiente base', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'api.screenscraper.fr') return (codigo: 403, cuerpo: '');
      if (uri.host == 'id.twitch.tv') return (codigo: 400, cuerpo: '{"message":"invalid client"}');
      if (uri.host == 'api.thegamesdb.net') return (codigo: 429, cuerpo: '');
      if (uri.host == 'api.rawg.io') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'results': [
              {'name': 'Aventura Inventada', 'slug': 'a'},
            ],
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura Inventada'), claves: _todas);
    expect(r.claveMal, {BaseJuegos.screenscraper, BaseJuegos.igdb});
    expect(r.limite, {BaseJuegos.theGamesDb});
    expect(r.juegos.single.enlaces.keys, [BaseJuegos.rawg]);
  });

  test('Depósito Legal: la ficha de la BNE da el título y se completa con las bases', () async {
    peticionLibros = (uri) async => (codigo: 200, cuerpo: _fichaBneJuego());
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'api.rawg.io' && uri.path == '/api/games') {
        expect(uri.queryParameters['search'], 'Aventura inventada');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'results': [
              {
                'name': 'Aventura Inventada',
                'slug': 'a',
                'background_image': 'https://m/x.jpg',
                'platforms': [
                  {
                    'platform': {'name': 'PlayStation 2'},
                  },
                ],
              },
            ],
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(
      const ConsultaJuego(depositoLegal: 'M-12345-2003'),
      claves: const ClavesJuegos(rawgClave: 'rawg'),
    );
    expect(r.tituloDe, BaseJuegos.bne.nombre);
    expect(r.titulo, 'Aventura inventada');
    final j = r.juegos.single;
    expect(j.depositoLegal, 'M 12345-2003');
    expect(j.portada, 'https://m/x.jpg');
    expect(j.enlaces.keys.toSet(), {BaseJuegos.bne, BaseJuegos.rawg});
  });

  test('código de barras: UPCitemdb da el título y la consola', () async {
    peticionProducto = (uri, cab) async => (
      codigo: 200,
      cuerpo: jsonEncode({
        'items': [
          {'title': 'Aventura Inventada (Nintendo Wii) PAL', 'category': 'Video Games'},
        ],
      }),
    );
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'api.rawg.io') {
        expect(uri.queryParameters['search'], 'Aventura Inventada');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'results': [
              {
                'name': 'Aventura Inventada',
                'slug': 'a',
                'platforms': [
                  {
                    'platform': {'name': 'Wii'},
                  },
                ],
              },
            ],
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(
      const ConsultaJuego(codigo: '0045496900000'),
      claves: const ClavesJuegos(rawgClave: 'rawg'),
    );
    expect(r.tituloDe, 'UPCitemdb');
    expect(r.juegos.single.plataforma, 'Wii');
  });

  test('código que ninguna base conoce y sin título: no hay «Buscar en más bases» (A55 con la APK 27)', () async {
    peticionProducto = (uri, cab) async => (codigo: 200, cuerpo: jsonEncode({'items': []}));
    peticionLibros = (uri) async =>
        (codigo: 200, cuerpo: '<searchRetrieveResponse><numberOfRecords>0</numberOfRecords></searchRetrieveResponse>');
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      return (codigo: 404, cuerpo: '');
    };
    final r = await buscarJuegos(const ConsultaJuego(codigo: '0023272003883'), claves: _todas);
    expect(r.juegos, isEmpty);
    expect(r.titulo, isEmpty);
    expect(r.quedanBases, isFalse);
    expect(pedidas.where((u) => u.host != 'api.upcitemdb.com'), isEmpty);
  });

  test('sin consola, a igualdad de título va primero el más antiguo (el original antes que los piratas)', () async {
    Map<String, dynamic> j(String sistema, String fecha) => {
      ..._ssJuego('Aventura Inventada', sistema),
      'dates': [
        {'region': 'eu', 'text': fecha},
      ],
    };
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      if (uri.host != 'api.screenscraper.fr') return (codigo: 404, cuerpo: '');
      return (
        codigo: 200,
        cuerpo: jsonEncode({
          'response': {
            'jeux': [j('Megadrive', '1996'), j('NES', '1995'), j('Super Nintendo', '1992-04-11'), j('Wii', '2007')],
          },
        }),
      );
    };
    final r = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura Inventada'), claves: _todas);
    expect(r.juegos.map((x) => x.anio).toList(), ['1992', '1995', '1996', '2007']);
  });

  test('dice a qué base pregunta en cada momento (con un título raro se recorren todas)', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async => (codigo: 404, cuerpo: '');
    final vistas = <String>[];
    await buscarJuegos(
      const ConsultaJuego(titulo: 'Título rarísimo inventado'),
      claves: _todas,
      alMirar: vistas.add,
    );
    expect(vistas, containsAllInOrder([BaseJuegos.screenscraper.nombre, BaseJuegos.rawg.nombre]));
  });

  test('arcade y Neo Geo: nombre corto de MAME, consola por las carpetas', () {
    expect(consultaJuegoDeNombre('mslug.zip', esArchivo: true).titulo, 'mslug');
    expect(consultaJuegoDeNombre('kof98_x.7z', esArchivo: true).titulo, 'kof98_x');
    expect(consultaJuegoDeNombre('Metal Slug (World).zip', esArchivo: true).titulo, 'Metal Slug');
    expect(plataformaDeCarpetas(['mslug', 'MAME 0.250', 'Roms'])?.nombre, 'Arcade');
    expect(plataformaDeCarpetas(['Neo Geo', 'Recreativas'])?.nombre, 'Neo Geo');
    expect(plataformaDeCarpetas(['FBNeo'])?.nombre, 'Arcade');
    expect(plataformaDeCarpetas(['Neo Geo Pocket Color'])?.nombre, 'Neo Geo Pocket Color');
    expect(nombreCortoArcade(const ConsultaJuego(titulo: 'mslug', plataforma: 'Arcade')), 'mslug');
    expect(nombreCortoArcade(const ConsultaJuego(titulo: 'mslug')), isNull);
    expect(nombreCortoArcade(const ConsultaJuego(titulo: 'Metal Slug', plataforma: 'Arcade')), isNull);
    expect(nombreCortoArcade(const ConsultaJuego(titulo: 'mslug', nombreArchivo: 'mslug.zip')), 'mslug');
    expect(nombreCortoArcade(const ConsultaJuego(titulo: 'zelda', nombreArchivo: 'zelda.nes')), isNull);
  });

  test('arcade: ScreenScraper reconoce el .zip por su nombre corto y da el título para las demás bases', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.path.endsWith('jeuInfos.php') && uri.queryParameters['romnom'] == 'mslug.zip') {
        // Primero Neo Geo (142): no está; luego MAME (75).
        if (uri.queryParameters['systemeid'] != '75') return (codigo: 404, cuerpo: 'Erreur : Jeu non trouvée !');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'response': {'jeu': _ssJuego('Disparos Inventados', 'Mame')},
          }),
        );
      }
      if (uri.host == 'api.thegamesdb.net' && uri.path.contains('ByGameName')) {
        expect(uri.queryParameters['name'], 'Disparos Inventados');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'data': {
              'games': [
                {'id': 9, 'game_title': 'Disparos Inventados', 'platform': 23},
              ],
            },
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    const k = ClavesJuegos(ssDevId: 'd', ssDevClave: 'c', tgdbClave: 't');
    const c = ConsultaJuego(titulo: 'mslug', plataforma: 'Neo Geo');
    final r = await buscarJuegos(c, claves: k);
    expect(pedidas.map((u) => u.queryParameters['systemeid']).toList(), ['142', '75']);
    expect(r.juegos.single.titulo, 'Disparos Inventados');
    expect(r.juegos.single.plataforma, 'Arcade');
    expect(r.titulo, 'Disparos Inventados');
    expect(r.tituloDe, 'ScreenScraper');
    final r2 = await buscarJuegos(c, claves: k, anterior: r);
    expect(r2.consultadas, contains(BaseJuegos.theGamesDb));
  });

  test('arcade: la lista de MAME y FinalBurn Neo da el título sin claves de ScreenScraper', () async {
    ponerNombresArcade({
      'zzhoop': (titulo: 'Canasta Inventada (ver. 1, checksum 0000)', anio: '1992', fabricante: 'Nadie', neoGeo: false),
    });
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'api.thegamesdb.net' && uri.path.contains('ByGameName')) {
        expect(uri.queryParameters['name'], 'Canasta Inventada');
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'data': {
              'games': [
                {'id': 9, 'game_title': 'Canasta Inventada', 'platform': 23},
              ],
            },
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    const k = ClavesJuegos(tgdbClave: 't');
    final r = await buscarJuegos(
      const ConsultaJuego(titulo: 'zzhoop', nombreArchivo: 'zzhoop.zip'),
      claves: k,
    );
    expect(r.titulo, 'Canasta Inventada');
    expect(r.tituloDe, baseNombresArcade);
    expect(r.juegos.single.titulo, 'Canasta Inventada');
    // Escrito a mano sin consola, no se toma como arcade («sonic» o «mario» serían juegos de consola).
    final r2 = await buscarJuegos(const ConsultaJuego(titulo: 'zzhoop'), claves: k);
    expect(r2.tituloDe, '');
  });

  test(
    'arcade por el título escrito: la lista da el nombre corto y ScreenScraper el juego (P605 con la APK 28)',
    () async {
      ponerNombresArcade({
        'zzrally': (titulo: 'Rally Inventado (World, Ver 1)', anio: '1993', fabricante: 'Nadie', neoGeo: false),
        'zzrallya': (titulo: 'Rally Inventado (Japan)', anio: '1993', fabricante: 'Nadie', neoGeo: false),
      });
      peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
        pedidas.add(uri);
        if (uri.path.endsWith('jeuInfos.php') && uri.queryParameters['romnom'] == 'zzrally.zip') {
          return (
            codigo: 200,
            cuerpo: jsonEncode({
              'response': {'jeu': _ssJuego('Rally Inventado', 'Gaelco')},
            }),
          );
        }
        if (uri.path.endsWith('jeuRecherche.php')) {
          // Buscando por el título, ScreenScraper da otros juegos con el mismo nombre (pasó con «World Rally»).
          return (
            codigo: 200,
            cuerpo: jsonEncode({
              'response': {
                'jeux': [_ssJuego('Rally Inventado', 'ZX Spectrum')],
              },
            }),
          );
        }
        return (codigo: 404, cuerpo: '');
      };
      const k = ClavesJuegos(ssDevId: 'd', ssDevClave: 'c');
      // Con la consola Arcade: el de arcade, solo y primero.
      final r = await buscarJuegos(
        const ConsultaJuego(titulo: 'rally inventado', plataforma: 'Arcade'),
        claves: k,
      );
      expect(r.juegos.first.plataforma, 'Arcade (Gaelco)');
      expect(pedidas.first.queryParameters['romnom'], 'zzrally.zip');
      // Sin consola: el de arcade sale entre los demás (puede ser otro juego del mismo nombre).
      pedidas.clear();
      final r2 = await buscarJuegos(const ConsultaJuego(titulo: 'rally inventado'), claves: k);
      expect(r2.juegos.map((j) => j.plataforma), containsAll(['Arcade (Gaelco)', 'ZX Spectrum']));
      // Sin consola y solo el principio del título («World Rally» → «World Rally Championship»).
      final r3 = await buscarJuegos(const ConsultaJuego(titulo: 'rally'), claves: k);
      expect(r3.juegos.map((j) => j.plataforma), containsAll(['Arcade (Gaelco)', 'ZX Spectrum']));
    },
  );

  test('la lista de arcade que lleva el programa', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    ponerNombresArcade(null);
    final a = await juegoArcade('thoop');
    expect(a?.titulo, startsWith('Thunder Hoop'));
    expect(a?.fabricante, 'Gaelco');
    expect((await juegoArcade('mslug'))?.neoGeo, isTrue);
    // «World Rally» con la consola Arcade: es «World Rally Championship» («wrally»), no la 2.
    expect(await cortoArcadeDeTitulo('World Rally', normalizarTitulo, empiezaPor: true), 'wrally');
    expect(await cortoArcadeDeTitulo('World Rally', normalizarTitulo), isNull);
    expect(await cortoArcadeDeTitulo('World Rally 2 Twin Racing', normalizarTitulo), 'wrally2');
    expect(await juegoArcade('noexiste123'), isNull);
    expect(tituloArcadeLimpio('Thunder Hoop (ver. 1, checksum 02a09f7d)'), 'Thunder Hoop');
    expect(
      tituloArcadeLimpio("The King of Fighters '98 - The Slugfest / King of Fighters '98 (NGM-2420)"),
      "The King of Fighters '98 - The Slugfest",
    );
  });

  test('«Buscar en más bases» pregunta a las que faltan y junta lo que dan', () async {
    peticionJuegos = (uri, {cabeceras = const {}, cuerpo}) async {
      pedidas.add(uri);
      if (uri.host == 'api.screenscraper.fr') {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'response': {
              'jeux': [_ssJuego('Aventura Inventada', 'Megadrive')],
            },
          }),
        );
      }
      if (uri.host == 'api.thegamesdb.net' && uri.path.contains('ByGameName')) {
        return (
          codigo: 200,
          cuerpo: jsonEncode({
            'data': {
              'games': [
                {'id': 9, 'game_title': 'Aventura Inventada 2', 'platform': 1},
              ],
            },
          }),
        );
      }
      return (codigo: 404, cuerpo: '');
    };
    const k = ClavesJuegos(ssDevId: 'd', ssDevClave: 'c', tgdbClave: 't');
    final r1 = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura Inventada'), claves: k);
    expect(r1.consultadas, {BaseJuegos.screenscraper});
    final r2 = await buscarJuegos(
      const ConsultaJuego(titulo: 'Aventura Inventada'),
      claves: k,
      anterior: r1,
    );
    expect(r2.consultadas, containsAll([BaseJuegos.screenscraper, BaseJuegos.theGamesDb, BaseJuegos.bne]));
    expect(r2.juegos.length, 2);
    expect(r2.juegos.first.titulo, 'Aventura Inventada');
    expect(r2.quedanBases, isFalse);
  });

  test('sin conexión: se dice', () async {
    peticionLibros = (uri) async => throw const SocketExceptionFalsa();
    final r = await buscarJuegos(const ConsultaJuego(titulo: 'Aventura'), claves: const ClavesJuegos());
    expect(r.juegos, isEmpty);
    expect(r.problema, isNotEmpty);
  });
}

class SocketExceptionFalsa implements Exception {
  const SocketExceptionFalsa();
  @override
  String toString() => 'sin red';
}
