// TotalTeca 2026 – datos de películas (DVD, Blu-ray, archivos de vídeo) desde TMDb (themoviedb.org), decidido
// por el usuario el 15/12/2026. Se busca por título (los DVD no tienen un identificador como los CD de audio),
// en castellano. La clave va dentro del programa (secreto TMDB_TOKEN de GitHub al compilar); si falta o TMDb la
// rechaza, el programa pide una y la guarda en los ajustes. Uso no comercial: hay que citar a TMDb.
import 'formato.dart';

import 'dart:convert';
import 'dart:io';

import '../idioma/idioma.dart';
import 'red.dart';

/// Clave (token de lectura de la API v4) con la que se compila el programa ('' si no se dio).
const tmdbTokenCompilado = String.fromEnvironment('TMDB_TOKEN');

/// Frase obligatoria de las condiciones de TMDb.
String get avisoTmdb => tr('Este programa usa la API de TMDB, pero TMDB no lo respalda ni lo certifica.');

/// Respuesta de TMDb: código HTTP y cuerpo.
typedef RespuestaTmdb = ({int codigo, String cuerpo});

/// Hace la petición a TMDb. Las pruebas lo sustituyen (en el entorno de desarrollo TMDb no se alcanza).
Future<RespuestaTmdb> Function(Uri uri, String token) peticionTmdb = _peticionRed;

Future<RespuestaTmdb> _peticionRed(Uri uri, String token) async {
  final cliente = await clienteHttp();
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

String get sinConexionTmdb =>
    tr('No se puede conectar con TMDb. Comprueba la conexión a Internet y vuelve a intentarlo dentro de un rato.');

String _problema(int codigo) => codigo == 429
    ? tr('TMDb pide ir más despacio. Espera unos segundos y vuelve a intentarlo.')
    : tr('TMDb no respondió bien (código {codigo}). Vuelve a intentarlo dentro de un rato.', {'codigo': codigo});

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

  /// «Título (Año)»: para los nombres de los informes y del póster guardado.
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

/// Título sin acentos ni signos, en minúsculas y con un espacio entre palabras («El Señor de los Anillos:» →
/// «el senor de los anillos»).
String normalizarTitulo(String t) {
  const de = 'áàäâãåéèëêíìïîóòöôõúùüûñçýÿ', a = 'aaaaaaeeeeiiiiooooouuuuncyy';
  final b = StringBuffer();
  for (final r in t.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = de.indexOf(c);
    b.write(i >= 0 ? a[i] : (RegExp(r'[a-z0-9]').hasMatch(c) ? c : ' '));
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Palabras que no dicen de qué película se trata (artículos, preposiciones, conjunciones… en castellano,
/// inglés, catalán, francés, italiano y portugués): no cuentan para el parecido ni se busca solo con ellas.
const palabrasVacias = {
  'el', 'la', 'los', 'las', 'lo', 'un', 'una', 'unos', 'unas', 'de', 'del', 'al', 'a', 'en', 'y', 'e', 'o', 'u', //
  'con', 'por', 'para', 'sin', 'sobre', 'entre', 'hacia', 'desde', 'hasta', 'que', 'su', 'sus', 'mi', 'tu', //
  'the', 'an', 'of', 'and', 'or', 'in', 'on', 'at', 'to', 'for', 'from', 'with', 'by', 'into', //
  'els', 'les', 'i', 'amb', 'le', 'des', 'du', 'et', 'il', 'gli', 'di', 'da', 'dos', 'das', 'na', //
};

/// Las palabras de [titulo] que sí dicen algo (sin [palabrasVacias]), ya normalizadas.
List<String> palabrasClave(String titulo) =>
    normalizarTitulo(titulo).split(' ').where((w) => w.isNotEmpty && !palabrasVacias.contains(w)).toList();

/// Palabras de las etiquetas de los discos y de los nombres de archivo que no son del título.
final _deEtiqueta = RegExp(
  r'\b(?:(?:disco|disc|disk|dvd|cd|bd|vol|volumen|parte|part|cara|side)\s*\d+|edici[oó]n|especial|coleccionista|'
  r'extendid[ao]|versi[oó]n|montaje|del director|director|remasterizad[ao]|pal|ntsc|regi[oó]n\s*\d*|'
  r'2 discos|dos discos|\d+ discos)\b',
  caseSensitive: false,
);

/// Otras formas de escribir [titulo] para buscarlo, de la más parecida a la que menos: las palabras pegadas
/// separadas («BladeRunner», «Matrix2»), sin lo propio de las etiquetas («Disco 1», «Edición especial»…) y
/// con menos palabras (las etiquetas de los DVD y los nombres de archivo no siempre lo llevan todo, o llevan
/// de más). Las palabras pegadas en mayúsculas («BLADERUNNER») se prueban aparte, partidas en dos.
String _partirPegadas(String w) {
  final re = RegExp(r'(?<=\p{L}{3})(del|los|las|the|and|de|la|el|of)(?=\p{L}{3})', caseSensitive: false, unicode: true);
  var x = w;
  // Al principio («loschicos» → «los chicos»).
  final ini = RegExp(r'^(los|las|el|la|the)(?=\p{L}{4})', caseSensitive: false, unicode: true).firstMatch(x);
  if (ini != null) x = '${x.substring(0, ini.end)} ${x.substring(ini.end)}';
  return x.split(' ').map((p) => p.replaceAllMapped(re, (m) => ' ${m[1]} ')).join(' ').replaceAll(RegExp(r'\s+'), ' ');
}

List<String> variantesTitulo(String titulo) {
  final out = <String>[];
  void anadir(String t) {
    final x = t.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s\-–—:,]+|[\s\-–—:,]+$'), '').trim();
    if (x.isEmpty || out.any((o) => normalizarTitulo(o) == normalizarTitulo(x))) return;
    out.add(x);
  }

  anadir(titulo);
  final separado = titulo
      .replaceAllMapped(RegExp(r'([a-záéíóúñ])([A-ZÁÉÍÓÚÑ])'), (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(RegExp(r'([A-Za-zÁÉÍÓÚÑáéíóúñ])(\d)'), (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(RegExp(r'(\d)([A-Za-zÁÉÍÓÚÑáéíóúñ])'), (m) => '${m[1]} ${m[2]}')
      .replaceAll(RegExp(r'[_.+&]'), ' ');
  anadir(separado);
  // Palabras que el lector de texto juntó («LOS CHICOSDELCORO», A55 con la APK 23): se separan los artículos y
  // preposiciones que hay dentro de las palabras largas.
  final partido = separado.replaceAllMapped(RegExp(r'\S{9,}'), (m) => _partirPegadas(m[0]!));
  if (partido != separado) anadir(partido);
  final limpio = separado.replaceAll(_deEtiqueta, ' ');
  anadir(limpio);
  // Con menos palabras: primero quitando del final, luego del principio (sin quedarse en palabras sueltas
  // muy cortas, que darían cualquier cosa).
  final palabras = limpio.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  // Solo las palabras que dicen algo («El señor de los anillos» → «señor anillos»).
  final clave = [
    for (final w in palabras)
      if (!palabrasVacias.contains(normalizarTitulo(w))) w,
  ];
  if (clave.length > 1 && clave.length < palabras.length) anadir(clave.join(' '));
  // Un trozo sirve si tiene alguna palabra que diga algo y no es demasiado corto; los artículos o
  // preposiciones que se queden en los bordes («El señor de») se quitan.
  bool sirve(List<String> ws) => palabrasClave(ws.join(' ')).join().length >= 4;
  bool vacia(String w) => palabrasVacias.contains(normalizarTitulo(w));
  // Quitando del final, el principio se deja tal cual («El señor de los anillos»), pero no se acaba en
  // «de», «los»…; quitando del principio, no se empieza por ellas.
  for (var k = palabras.length - 1; k >= 1; k--) {
    var b = k;
    while (b > 0 && vacia(palabras[b - 1])) {
      b--;
    }
    final ws = palabras.sublist(0, b);
    if (sirve(ws)) anadir(ws.join(' '));
  }
  for (var k = palabras.length - 1; k >= 1; k--) {
    var a = palabras.length - k;
    while (a < palabras.length && vacia(palabras[a])) {
      a++;
    }
    final ws = palabras.sublist(a);
    if (sirve(ws)) anadir(ws.join(' '));
  }
  return out;
}

/// Puntos de parecido de [p] con lo buscado: cuántas palabras de [consulta] están en su título (en cualquier
/// orden), si el título sin espacios es lo buscado sin espacios («BLADERUNNER» = «Blade Runner») y si el año
/// coincide.
int parecidoTmdb(PeliculaTmdb p, String consulta, String anio) {
  final q = normalizarTitulo(consulta);
  if (q.isEmpty) return 0;
  // Solo cuentan las palabras que dicen algo (no «el», «de», «the»…); si no hay ninguna, todas.
  final clave = palabrasClave(consulta);
  final buscadas = clave.isEmpty ? q.split(' ') : clave;
  var puntos = 0;
  for (final t in {normalizarTitulo(p.titulo), normalizarTitulo(p.tituloOriginal)}) {
    final palabras = t.split(' ').toSet();
    var n = 0;
    for (final w in buscadas) {
      if (palabras.contains(w)) n++;
    }
    var x = buscadas.isEmpty ? 0 : (n * 10 ~/ buscadas.length);
    if (t.replaceAll(' ', '') == q.replaceAll(' ', '')) x += 20;
    if (x > puntos) puntos = x;
  }
  if (anio.isNotEmpty && p.anio == anio) puntos += 5;
  return puntos;
}

/// Hasta cuántas peticiones hace una búsqueda probando otras formas del título.
const _maxPeticionesBusqueda = 16;

/// Busca películas por título (y año, si se da). Si no sale nada, prueba otras formas del título
/// ([variantesTitulo] y las palabras pegadas partidas en dos) y ordena lo que sale por parecido con lo escrito
/// (las palabras pueden ir en otro orden). Nunca lanza.
Future<BusquedaTmdb> buscarPeliculas(String titulo, String anio, String token) async {
  if (titulo.trim().isEmpty) return BusquedaTmdb([], problema: tr('Escribe el título de la película.'));
  final conAnio = RegExp(r'^\d{4}$').hasMatch(anio.trim()) ? anio.trim() : '';
  var peticiones = 0;
  try {
    Future<Map<String, dynamic>> pedir(String q, bool usarAnio) {
      peticiones++;
      return _pedirJson('/3/search/movie', {
        'query': q,
        if (usarAnio && conAnio.isNotEmpty) 'year': conAnio,
        'language': enIngles ? 'en-US' : 'es-ES',
        'include_adult': 'false',
      }, token);
    }

    List<PeliculaTmdb> lista(Map<String, dynamic> j) => [
      for (final r in (j['results'] as List? ?? const []).whereType<Map>()) PeliculaTmdb.desdeJson(r),
    ];

    BusquedaTmdb resultado(Map<String, dynamic> j, String consulta) {
      final l = lista(j);
      // Por parecido con lo buscado; a igual parecido, en el orden de TMDb.
      final orden = [for (var i = 0; i < l.length; i++) (i, l[i], parecidoTmdb(l[i], consulta, conAnio))];
      orden.sort((a, b) => b.$3 != a.$3 ? b.$3 - a.$3 : a.$1 - b.$1);
      return BusquedaTmdb([for (final x in orden) x.$2], total: (j['total_results'] as num?)?.toInt() ?? l.length);
    }

    final variantes = variantesTitulo(titulo.trim());
    for (var i = 0; i < variantes.length && peticiones < _maxPeticionesBusqueda; i++) {
      final q = variantes[i];
      var j = await pedir(q, true);
      // Con el año puede no salir (el del archivo no siempre es el del estreno): se prueba sin él.
      if (lista(j).isEmpty && conAnio.isNotEmpty) j = await pedir(q, false);
      if (lista(j).isNotEmpty) return resultado(j, titulo);
    }
    // Una sola palabra larga («BLADERUNNER»): partida en dos por cada sitio, hasta dar con una película
    // cuyo título, sin espacios, sea esa palabra.
    final pegada = normalizarTitulo(titulo).replaceAll(' ', '');
    if (!normalizarTitulo(titulo).contains(' ') && pegada.length >= 6) {
      for (var k = 3; k <= pegada.length - 3 && peticiones < _maxPeticionesBusqueda; k++) {
        final j = await pedir('${pegada.substring(0, k)} ${pegada.substring(k)}', false);
        final l = lista(j);
        if (l.any((p) => parecidoTmdb(p, titulo, '') >= 20)) return resultado(j, titulo);
      }
    }
    return BusquedaTmdb([], problema: sinResultadosTmdb);
  } on ClaveTmdbNoValida {
    return BusquedaTmdb([], claveNoValida: true, problema: tr('TMDb no acepta la clave.'));
  } on FormatException {
    return BusquedaTmdb([], problema: tr('TMDb respondió algo que no se entiende. Vuelve a intentarlo.'));
  } on String catch (p) {
    return BusquedaTmdb([], problema: p);
  } catch (_) {
    return BusquedaTmdb([], problema: sinConexionTmdb);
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
      : tr('{x} h {x2} min', {'x': duracionMin ~/ 60, 'x2': (duracionMin % 60).toString().padLeft(2, '0')});

  /// Página de la película en TMDb.
  String get enlace => 'https://www.themoviedb.org/movie/${pelicula.id}';

  /// Datos en el orden de la pantalla y de los informes (sin los vacíos).
  List<(String, String)> get datos => [
    (tr('Título'), pelicula.titulo),
    if (pelicula.tituloOriginal != pelicula.titulo) (tr('Título original'), pelicula.tituloOriginal),
    (tr('Año'), pelicula.anio),
    (tr('Duración'), duracion),
    (tr('Géneros'), generos.join(', ')),
    (tr('Dirección'), directores.join(', ')),
    (tr('Guion'), guion.join(', ')),
    (tr('País'), paises.join(', ')),
    (tr('Valoración en TMDb'), nota > 0 ? tr('{x} de 10', {'x': decimal(nota, 1)}) : ''),
    (tr('Lema'), lema),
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
    final j = await _pedirJson('/3/movie/$id', {
      'language': enIngles ? 'en-US' : 'es-ES',
      'append_to_response': 'credits',
    }, token);
    var f = fichaDesdeJson(j);
    if (f.sinopsis.isEmpty && !enIngles) {
      try {
        final en = await _pedirJson('/3/movie/$id', {'language': 'en-US'}, token);
        final s = '${en['overview'] ?? ''}';
        if (s.isNotEmpty) {
          f = fichaDesdeJson({...j, 'overview': '$s (en inglés: no la hay en castellano)'});
        }
      } catch (_) {}
    }
    return f;
  } on ClaveTmdbNoValida {
    return FichaTmdb(pelicula: vacia, claveNoValida: true, problema: tr('TMDb no acepta la clave.'));
  } on FormatException {
    return FichaTmdb(pelicula: vacia, problema: tr('TMDb respondió algo que no se entiende. Vuelve a intentarlo.'));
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
///
/// Con [deEtiqueta] (etiqueta de un disco: «LOS_CHICOS_DEL_CORO_SCN»), se quitan del final las coletillas que ponen
/// las distribuidoras y los programas de grabación: SCN, DVD, DVD9, PAL, ES, SPA, DISC1, D1, R2… (pedido por el
/// usuario el 26/12/2026: buscaba «Los Chicos Del Coro Scn»).
({String titulo, String anio}) consultaDeNombre(String nombre, {bool esArchivo = false, bool deEtiqueta = false}) {
  var t = nombre.trim();
  if (deEtiqueta) t = sinColetillasEtiqueta(t);
  if (esArchivo) {
    final i = t.lastIndexOf('.');
    if (i > 0 && t.length - i <= 5) t = t.substring(0, i);
  }
  t = t.replaceAll(RegExp(r'[._]+'), ' ').trim();
  var anio = '';
  // El año delante: «(2012) - Los Vengadores», «[2012] Los Vengadores», «2012 - Los Vengadores» (n257). Sin
  // paréntesis ni guion no se toma, porque puede ser parte del título («2001 Una odisea del espacio»).
  final delante = RegExp(
    r'^(?:[\(\[]((?:19|20)\d\d)[\)\]]\s*[-–—:]?|((?:19|20)\d\d)\s*[-–—:])\s*(.*\S.*)$',
  ).firstMatch(t);
  if (delante != null) {
    anio = delante.group(1) ?? delante.group(2)!;
    t = delante.group(3)!.trim();
  }
  // El año: el que va entre paréntesis o corchetes y, si no, el último que aparece («Blade Runner 2049 (2017)»,
  // «2001 Una odisea del espacio 1968»), siempre que deje algo de título delante («1917» es un título).
  final conMarcas = RegExp(r'[\(\[]((?:19|20)\d\d)[\)\]]').firstMatch(t);
  final sueltos = RegExp(r'(?<=\s)((?:19|20)\d\d)(?=\s|$)').allMatches(t).toList();
  final a = conMarcas ?? (sueltos.isEmpty ? null : sueltos.last);
  if (a != null && t.substring(0, a.start).trim().isNotEmpty && (anio.isEmpty || conMarcas != null)) {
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
  var titulo = palabras.join(' ').replaceAll(RegExp(r'^\s*[-–—:]\s*|\s*[-–—:]\s*$'), '').trim();
  // Todo en mayúsculas (etiquetas de disco): la primera letra de cada palabra en mayúscula.
  if (titulo == titulo.toUpperCase() && titulo.contains(RegExp(r'[A-Z]'))) {
    titulo = titulo.toLowerCase().split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  }
  return (titulo: titulo, anio: anio);
}

/// Quita del final de la etiqueta de un disco las coletillas técnicas (ver [consultaDeNombre]); nunca la deja vacía.
String sinColetillasEtiqueta(String etiqueta) {
  final coletilla = RegExp(
    r'^(scn|dvd\d*|dvdr|bd\d*|bluray|pal|ntsc|secam|r[1-6]|es|esp|spa|spain|eur|euro|ws|fs|se|'
    r'(disc|disk|dis|cd|dvd|d)[-_ ]?\d{1,2}|\d{1,2}of\d{1,2}|vol\d*)$',
    caseSensitive: false,
  );
  final palabras = etiqueta.split(RegExp(r'[\s._-]+')).where((w) => w.isNotEmpty).toList();
  while (palabras.length > 1 && coletilla.hasMatch(palabras.last)) {
    palabras.removeLast();
  }
  // «… DISC 1»: el número suelto tras «DISC» también.
  if (palabras.length > 2 &&
      RegExp(r'^\d{1,2}$').hasMatch(palabras.last) &&
      RegExp(r'^(disc|disk|cd|dvd|vol)$', caseSensitive: false).hasMatch(palabras[palabras.length - 2])) {
    palabras.removeRange(palabras.length - 2, palabras.length);
    while (palabras.length > 1 && coletilla.hasMatch(palabras.last)) {
      palabras.removeLast();
    }
  }
  return palabras.join(' ');
}

/// Lo que dice una búsqueda que no encuentra nada.
String get sinResultadosTmdb =>
    tr('TMDb no tiene ninguna película con ese título. Prueba con menos palabras o con el título original.');
