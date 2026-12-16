// TotalTeca 2026 – datos de películas (DVD, Blu-ray, archivos de vídeo) desde TMDb (themoviedb.org), decidido
// por el usuario el 15/12/2026. Se busca por título (los DVD no tienen un identificador como los CD de audio),
// en castellano. La clave va dentro del programa (secreto TMDB_TOKEN de GitHub al compilar); si falta o TMDb la
// rechaza, el programa pide una y la guarda en los ajustes. Uso no comercial: hay que citar a TMDb.
import 'dart:convert';
import 'dart:io';

/// Clave (token de lectura de la API v4) con la que se compila el programa ('' si no se dio).
const tmdbTokenCompilado = String.fromEnvironment('TMDB_TOKEN');

/// Frase obligatoria de las condiciones de TMDb.
const avisoTmdb = 'Este programa usa la API de TMDB, pero TMDB no lo respalda ni lo certifica.';

/// Respuesta de TMDb: código HTTP y cuerpo.
typedef RespuestaTmdb = ({int codigo, String cuerpo});

/// Hace la petición a TMDb. Las pruebas lo sustituyen (en el entorno de desarrollo TMDb no se alcanza).
Future<RespuestaTmdb> Function(Uri uri, String token) peticionTmdb = _peticionRed;

Future<RespuestaTmdb> _peticionRed(Uri uri, String token) async {
  final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final pet = await cliente.getUrl(uri);
    pet.headers
      ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
      ..set(HttpHeaders.acceptHeader, 'application/json');
    final resp = await pet.close().timeout(const Duration(seconds: 15));
    final cuerpo = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 30));
    return (codigo: resp.statusCode, cuerpo: cuerpo);
  } finally {
    cliente.close(force: true);
  }
}

/// TMDb rechazó la clave (401): hay que pedir otra.
class ClaveTmdbNoValida implements Exception {
  const ClaveTmdbNoValida();
}

const sinConexionTmdb =
    'No se puede conectar con TMDb. Comprueba la conexión a Internet y vuelve a intentarlo dentro de un rato.';

String _problema(int codigo) => codigo == 429
    ? 'TMDb pide ir más despacio. Espera unos segundos y vuelve a intentarlo.'
    : 'TMDb no respondió bien (código $codigo). Vuelve a intentarlo dentro de un rato.';

Future<Map<String, dynamic>> _pedirJson(String ruta, Map<String, String> parametros, String token) async {
  if (token.trim().isEmpty) throw const ClaveTmdbNoValida();
  final uri = Uri.https('api.themoviedb.org', ruta, parametros);
  var r = await peticionTmdb(uri, token.trim());
  if (r.codigo == 429) {
    await Future<void>.delayed(const Duration(seconds: 2));
    r = await peticionTmdb(uri, token.trim());
  }
  if (r.codigo == 401) throw const ClaveTmdbNoValida();
  if (r.codigo != 200) throw _problema(r.codigo);
  return jsonDecode(r.cuerpo) as Map<String, dynamic>;
}

/// Imagen de TMDb ('' si no hay): [tam] w92, w185, w342, w500, w780 u original.
String imagenTmdb(String ruta, {String tam = 'w185'}) => ruta.isEmpty ? '' : 'https://image.tmdb.org/t/p/$tam$ruta';

/// Una película de la lista de resultados.
class PeliculaTmdb {
  const PeliculaTmdb({
    required this.id,
    required this.titulo,
    required this.tituloOriginal,
    required this.fecha,
    this.poster = '',
    this.resumen = '',
  });
  factory PeliculaTmdb.desdeJson(Map j) => PeliculaTmdb(
    id: (j['id'] as num?)?.toInt() ?? 0,
    titulo: '${j['title'] ?? ''}',
    tituloOriginal: '${j['original_title'] ?? ''}',
    fecha: '${j['release_date'] ?? ''}',
    poster: '${j['poster_path'] ?? ''}',
    resumen: '${j['overview'] ?? ''}',
  );
  final int id;
  final String titulo, tituloOriginal, fecha, poster, resumen;
  String get anio => fecha.length >= 4 ? fecha.substring(0, 4) : '';

  /// «Título (Año)»: así se llama la unidad al guardarla en el catálogo.
  String get nombre => anio.isEmpty ? titulo : '$titulo ($anio)';
}

/// Resultado de una búsqueda.
class BusquedaTmdb {
  const BusquedaTmdb(this.peliculas, {this.total = 0, this.problema = '', this.claveNoValida = false});
  final List<PeliculaTmdb> peliculas;
  final int total;
  final String problema;
  final bool claveNoValida;
}

/// Busca películas por título (y año, si se da). Nunca lanza.
Future<BusquedaTmdb> buscarPeliculas(String titulo, String anio, String token) async {
  if (titulo.trim().isEmpty) return const BusquedaTmdb([], problema: 'Escribe el título de la película.');
  try {
    Future<Map<String, dynamic>> pedir(bool conAnio) => _pedirJson('/3/search/movie', {
      'query': titulo.trim(),
      if (conAnio && RegExp(r'^\d{4}$').hasMatch(anio.trim())) 'year': anio.trim(),
      'language': 'es-ES',
      'include_adult': 'false',
    }, token);
    var j = await pedir(true);
    // Con el año puede no salir (el del archivo no siempre es el del estreno): se prueba sin él.
    if ((j['results'] as List? ?? const []).isEmpty && anio.trim().isNotEmpty) j = await pedir(false);
    final l = [for (final r in (j['results'] as List? ?? const []).whereType<Map>()) PeliculaTmdb.desdeJson(r)];
    return BusquedaTmdb(
      l,
      total: (j['total_results'] as num?)?.toInt() ?? l.length,
      problema: l.isEmpty
          ? 'TMDb no tiene ninguna película con ese título. Prueba con menos palabras o con el título original.'
          : '',
    );
  } on ClaveTmdbNoValida {
    return const BusquedaTmdb([], claveNoValida: true, problema: 'TMDb no acepta la clave.');
  } on FormatException {
    return const BusquedaTmdb([], problema: 'TMDb respondió algo que no se entiende. Vuelve a intentarlo.');
  } on String catch (p) {
    return BusquedaTmdb([], problema: p);
  } catch (_) {
    return const BusquedaTmdb([], problema: sinConexionTmdb);
  }
}

/// Persona del reparto con su personaje.
typedef Actor = ({String nombre, String personaje});

/// Todos los datos de una película.
class FichaTmdb {
  const FichaTmdb({
    required this.pelicula,
    this.duracionMin = 0,
    this.generos = const [],
    this.directores = const [],
    this.guion = const [],
    this.reparto = const [],
    this.paises = const [],
    this.sinopsis = '',
    this.lema = '',
    this.nota = 0,
    this.imdb = '',
    this.problema = '',
    this.claveNoValida = false,
  });
  final PeliculaTmdb pelicula;
  final int duracionMin;
  final List<String> generos, directores, guion, paises;
  final List<Actor> reparto;
  final String sinopsis, lema, imdb, problema;
  final double nota;
  final bool claveNoValida;

  bool get valida => problema.isEmpty && pelicula.id > 0;

  String get duracion => duracionMin <= 0
      ? ''
      : duracionMin < 60
      ? '$duracionMin min'
      : '${duracionMin ~/ 60} h ${(duracionMin % 60).toString().padLeft(2, '0')} min';

  /// Página de la película en TMDb.
  String get enlace => 'https://www.themoviedb.org/movie/${pelicula.id}';

  /// Datos en el orden de la pantalla y de los informes (sin los vacíos).
  List<(String, String)> get datos => [
    ('Título', pelicula.titulo),
    if (pelicula.tituloOriginal != pelicula.titulo) ('Título original', pelicula.tituloOriginal),
    ('Año', pelicula.anio),
    ('Duración', duracion),
    ('Géneros', generos.join(', ')),
    ('Dirección', directores.join(', ')),
    ('Guion', guion.join(', ')),
    ('País', paises.join(', ')),
    ('Valoración en TMDb', nota > 0 ? '${nota.toStringAsFixed(1).replaceAll('.', ',')} de 10' : ''),
    ('Lema', lema),
  ].where((x) => x.$2.isNotEmpty).toList();
}

FichaTmdb fichaDesdeJson(Map<String, dynamic> j) {
  final cred = j['credits'] as Map? ?? const {};
  final equipo = (cred['crew'] as List? ?? const []).whereType<Map>();
  List<String> trabajo(Set<String> t) => <String>{
    for (final c in equipo)
      if (t.contains('${c['job']}')) '${c['name']}',
  }.toList();
  return FichaTmdb(
    pelicula: PeliculaTmdb.desdeJson(j),
    duracionMin: (j['runtime'] as num?)?.toInt() ?? 0,
    generos: [for (final g in (j['genres'] as List? ?? const []).whereType<Map>()) '${g['name']}'],
    directores: trabajo({'Director'}),
    guion: trabajo({'Screenplay', 'Writer'}),
    reparto: [
      for (final a in (cred['cast'] as List? ?? const []).whereType<Map>().take(10))
        (nombre: '${a['name'] ?? ''}', personaje: '${a['character'] ?? ''}'),
    ],
    paises: [for (final p in (j['production_countries'] as List? ?? const []).whereType<Map>()) '${p['name']}'],
    sinopsis: '${j['overview'] ?? ''}',
    lema: '${j['tagline'] ?? ''}',
    nota: (j['vote_average'] as num?)?.toDouble() ?? 0,
    imdb: '${j['imdb_id'] ?? ''}',
  );
}

/// Pide todos los datos de la película [id], en castellano (si no tiene sinopsis en castellano, la inglesa).
/// Nunca lanza.
Future<FichaTmdb> pedirFicha(int id, String token) async {
  final vacia = PeliculaTmdb(id: id, titulo: '', tituloOriginal: '', fecha: '');
  try {
    final j = await _pedirJson('/3/movie/$id', {'language': 'es-ES', 'append_to_response': 'credits'}, token);
    var f = fichaDesdeJson(j);
    if (f.sinopsis.isEmpty) {
      try {
        final en = await _pedirJson('/3/movie/$id', {'language': 'en-US'}, token);
        final s = '${en['overview'] ?? ''}';
        if (s.isNotEmpty) f = fichaDesdeJson({...j, 'overview': '$s (en inglés: no la hay en castellano)'});
      } catch (_) {}
    }
    return f;
  } on ClaveTmdbNoValida {
    return FichaTmdb(pelicula: vacia, claveNoValida: true, problema: 'TMDb no acepta la clave.');
  } on FormatException {
    return FichaTmdb(pelicula: vacia, problema: 'TMDb respondió algo que no se entiende. Vuelve a intentarlo.');
  } on String catch (p) {
    return FichaTmdb(pelicula: vacia, problema: p);
  } catch (_) {
    return FichaTmdb(pelicula: vacia, problema: sinConexionTmdb);
  }
}

/// Palabras de los nombres de archivos de vídeo que no son del título (calidad, origen, códecs, idiomas…).
const _ruido = {
  '480p',
  '576p',
  '720p',
  '1080p',
  '1080i',
  '2160p',
  '4k',
  'uhd',
  'hd',
  'fullhd',
  'bluray',
  'blu',
  'ray',
  'bdrip',
  'brrip',
  'bdremux',
  'remux',
  'webrip',
  'web',
  'dl',
  'webdl',
  'hdtv',
  'dvdrip',
  'dvdscr',
  'dvd',
  'dvd5',
  'dvd9',
  'xvid',
  'divx',
  'x264',
  'x265',
  'h264',
  'h265',
  'hevc',
  'avc',
  'aac',
  'ac3',
  'dts',
  'dd5',
  'ddp5',
  'truehd',
  'atmos',
  'hdr',
  'hdr10',
  'dv',
  'sdr',
  '10bit',
  '8bit',
  'multi',
  'dual',
  'castellano',
  'spanish',
  'espanol',
  'español',
  'latino',
  'esp',
  'eng',
  'english',
  'vose',
  'vos',
  'subs',
  'subtitulado',
  'proper',
  'repack',
  'extended',
  'unrated',
  'remastered',
  'directors',
  'cut',
  'imax',
  'mkv',
  'mp4',
  'avi',
  'disc',
  'disco',
  'd1',
  'd2',
  'cd1',
  'cd2',
  'part1',
  'part2',
  'video',
  'ts',
};

/// Título y año para buscar a partir del nombre de un archivo, carpeta o etiqueta de disco:
/// «El.Padrino.1972.1080p.BluRay.x264.mkv» → («El Padrino», «1972»); «THE_GODFATHER» → («The Godfather», '').
({String titulo, String anio}) consultaDeNombre(String nombre, {bool esArchivo = false}) {
  var t = nombre.trim();
  if (esArchivo) {
    final i = t.lastIndexOf('.');
    if (i > 0 && t.length - i <= 5) t = t.substring(0, i);
  }
  t = t.replaceAll(RegExp(r'[._]+'), ' ');
  var anio = '';
  // El año: el que va entre paréntesis o corchetes y, si no, el último que aparece («Blade Runner 2049 (2017)»,
  // «2001 Una odisea del espacio 1968»), siempre que deje algo de título delante («1917» es un título).
  final conMarcas = RegExp(r'[\(\[]((?:19|20)\d\d)[\)\]]').firstMatch(t);
  final sueltos = RegExp(r'(?<=\s)((?:19|20)\d\d)(?=\s|$)').allMatches(t).toList();
  final a = conMarcas ?? (sueltos.isEmpty ? null : sueltos.last);
  if (a != null && t.substring(0, a.start).trim().isNotEmpty) {
    anio = a.group(1)!;
    // Lo que va tras el año suele ser la calidad, el origen…
    t = t.substring(0, a.start).trim();
  }
  t = t.replaceAll(RegExp(r'\[[^\]]*\]|\([^\)]*\)'), ' ');
  final palabras = [
    for (final w in t.split(RegExp(r'\s+')))
      if (w.isNotEmpty && !_ruido.contains(w.toLowerCase()) && !RegExp(r'^\d+(\.\d)?ch$').hasMatch(w.toLowerCase())) w,
  ];
  // Sin palabras de calidad delante; el guion suelto del final («Título -») fuera.
  var titulo = palabras.join(' ').replaceAll(RegExp(r'\s*-\s*$'), '').trim();
  // Todo en mayúsculas (etiquetas de disco): la primera letra de cada palabra en mayúscula.
  if (titulo == titulo.toUpperCase() && titulo.contains(RegExp(r'[A-Z]'))) {
    titulo = titulo.toLowerCase().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  }
  return (titulo: titulo, anio: anio);
}
