// TotalTeca 2026 – datos de juegos (pedido por el usuario el 24/12/2026): por título (y consola), por las huellas
// de la ROM (CRC32, MD5, SHA-1), por el código de barras de la caja o por el Depósito Legal de las ediciones de
// España. Bases, en este orden: ScreenScraper, IGDB, TheGamesDB y RAWG (todas piden registro: una clave que lleva el
// programa o que pone el usuario) y la Biblioteca Nacional de España (sin clave). Búsqueda en cadena: en cuanto una
// base lo encuentra, se para; «Buscar en más bases» pregunta a las que faltan. Solo consulta: no cambia el catálogo.
//
// OJO: las webs de las bases de juegos no se alcanzan desde el entorno de desarrollo; el formato de sus respuestas
// sale de su documentación y está comprobado solo con respuestas simuladas (test/juegos_test.dart).
import 'dart:convert';
import 'dart:io';

import '../idioma/idioma.dart';
import 'cache_juegos.dart';
import 'codigo_producto.dart' show peticionProducto;
import 'nombres_arcade.dart';
import 'libros.dart' show FichaBne, buscarEnBnePorTitulo, buscarPorDepositoLegal, fichaPorCodigoBarras;
import 'red.dart';
import 'tmdb.dart' show normalizarTitulo, palabrasClave;

// --- Claves --------------------------------------------------------------------------------------------------

/// Claves que lleva el programa (secretos de GitHub); las de los ajustes mandan sobre ellas.
const ssDevIdCompilado = String.fromEnvironment('SCREENSCRAPER_DEVID');
const ssDevClaveCompilada = String.fromEnvironment('SCREENSCRAPER_DEVPASSWORD');
const igdbIdCompilado = String.fromEnvironment('IGDB_CLIENT_ID');
const igdbSecretoCompilado = String.fromEnvironment('IGDB_CLIENT_SECRET');
const tgdbClaveCompilada = String.fromEnvironment('THEGAMESDB_KEY');
const rawgClaveCompilada = String.fromEnvironment('RAWG_KEY');

/// Las claves de las bases de juegos. ScreenScraper pide las de desarrollador del programa (devid y devpassword) y,
/// para buscar más al día, la cuenta de quien lo usa (usuario y contraseña, opcional).
class ClavesJuegos {
  const ClavesJuegos({
    this.ssDevId = '',
    this.ssDevClave = '',
    this.ssUsuario = '',
    this.ssClave = '',
    this.igdbId = '',
    this.igdbSecreto = '',
    this.tgdbClave = '',
    this.rawgClave = '',
  });
  final String ssDevId, ssDevClave, ssUsuario, ssClave, igdbId, igdbSecreto, tgdbClave, rawgClave;

  /// Las que lleva el programa.
  static const compiladas = ClavesJuegos(
    ssDevId: ssDevIdCompilado,
    ssDevClave: ssDevClaveCompilada,
    igdbId: igdbIdCompilado,
    igdbSecreto: igdbSecretoCompilado,
    tgdbClave: tgdbClaveCompilada,
    rawgClave: rawgClaveCompilada,
  );

  /// true si con estas claves se puede preguntar a [b].
  bool tiene(BaseJuegos b) => switch (b) {
    BaseJuegos.screenscraper => ssDevId.trim().isNotEmpty && ssDevClave.trim().isNotEmpty,
    BaseJuegos.igdb => igdbId.trim().isNotEmpty && igdbSecreto.trim().isNotEmpty,
    BaseJuegos.theGamesDb => tgdbClave.trim().isNotEmpty,
    BaseJuegos.rawg => rawgClave.trim().isNotEmpty,
    BaseJuegos.bne => true,
  };
}

/// Las claves que se usan (las pone EstadoApp: las de los ajustes o, si faltan, las del programa).
ClavesJuegos Function() clavesJuegosActuales = () => ClavesJuegos.compiladas;

enum BaseJuegos {
  screenscraper('ScreenScraper'),
  igdb('IGDB'),
  theGamesDb('TheGamesDB'),
  rawg('RAWG'),
  bne('Biblioteca Nacional de España');

  const BaseJuegos(this.nombre);
  final String nombre;
}

// --- Plataformas ---------------------------------------------------------------------------------------------

/// Una consola u ordenador: su nombre, otras formas de llamarla (en las bases y en las cajas), las extensiones de
/// sus ROM e imágenes y su número en ScreenScraper (0 = sin comprobar: no se manda).
class Plataforma {
  const Plataforma(this.nombre, this.alias, {this.extensiones = const [], this.ss = 0});
  final String nombre;
  final List<String> alias;
  final List<String> extensiones;
  final int ss;
}

const plataformas = <Plataforma>[
  Plataforma(
    'NES',
    ['nintendo entertainment system', 'famicom', 'family computer', 'nes'],
    extensiones: ['nes', 'fds', 'unf', 'unif'],
    ss: 3,
  ),
  Plataforma(
    'Super Nintendo',
    ['super nintendo entertainment system', 'super nes', 'snes', 'super famicom'],
    extensiones: ['sfc', 'smc', 'fig', 'swc'],
    ss: 4,
  ),
  Plataforma('Nintendo 64', ['nintendo 64', 'n64'], extensiones: ['n64', 'z64', 'v64'], ss: 14),
  Plataforma('GameCube', ['nintendo gamecube', 'gamecube', 'game cube', 'ngc'], extensiones: ['gcm', 'gcz'], ss: 13),
  Plataforma('Wii U', ['nintendo wii u', 'wii u', 'wiiu'], extensiones: ['wud', 'wux', 'rpx']),
  Plataforma('Wii', ['nintendo wii', 'wii'], extensiones: ['wbfs', 'wad', 'rvz'], ss: 16),
  Plataforma('Nintendo Switch', ['nintendo switch', 'switch'], extensiones: ['nsp', 'xci', 'nsz']),
  Plataforma('Game Boy Color', ['game boy color', 'gameboy color', 'gbc'], extensiones: ['gbc'], ss: 10),
  Plataforma('Game Boy Advance', ['game boy advance', 'gameboy advance', 'gba'], extensiones: ['gba'], ss: 12),
  Plataforma('Game Boy', ['nintendo game boy', 'game boy', 'gameboy'], extensiones: ['gb'], ss: 9),
  Plataforma('Nintendo 3DS', ['new nintendo 3ds', 'nintendo 3ds', '3ds'], extensiones: ['3ds', 'cia', 'cci'], ss: 17),
  Plataforma('Nintendo DS', ['nintendo ds', 'nintendo dsi', 'nds'], extensiones: ['nds', 'dsi'], ss: 15),
  Plataforma('Virtual Boy', ['virtual boy'], extensiones: ['vb', 'vboy']),
  Plataforma('Master System', ['sega master system', 'master system', 'mark iii', 'sms'], extensiones: ['sms'], ss: 2),
  Plataforma(
    'Mega Drive',
    ['sega mega drive', 'sega genesis', 'mega drive', 'megadrive', 'genesis'],
    extensiones: ['md', 'gen', 'smd'],
    ss: 1,
  ),
  Plataforma('Mega-CD', ['sega mega cd', 'sega cd', 'mega cd', 'mega-cd'], ss: 20),
  Plataforma('32X', ['sega 32x', '32x'], extensiones: ['32x'], ss: 19),
  Plataforma('Game Gear', ['sega game gear', 'game gear'], extensiones: ['gg'], ss: 21),
  Plataforma('Saturn', ['sega saturn', 'saturn'], ss: 22),
  Plataforma('Dreamcast', ['sega dreamcast', 'dreamcast'], extensiones: ['cdi', 'gdi'], ss: 23),
  Plataforma('PlayStation 5', ['playstation 5', 'ps5']),
  Plataforma('PlayStation 4', ['playstation 4', 'ps4']),
  Plataforma('PlayStation 3', ['playstation 3', 'ps3']),
  Plataforma('PlayStation 2', ['playstation 2', 'ps2'], ss: 58),
  Plataforma('PS Vita', ['playstation vita', 'ps vita', 'psvita'], extensiones: ['vpk']),
  Plataforma('PSP', ['playstation portable', 'psp'], extensiones: ['cso', 'pbp'], ss: 61),
  Plataforma('PlayStation', ['playstation 1', 'playstation', 'ps one', 'psone', 'psx', 'ps1'], ss: 57),
  Plataforma('Xbox Series X|S', ['xbox series x', 'xbox series s', 'xbox series']),
  Plataforma('Xbox One', ['xbox one']),
  Plataforma('Xbox 360', ['xbox 360']),
  Plataforma('Xbox', ['microsoft xbox', 'xbox']),
  Plataforma('MS-DOS', ['ms-dos', 'msdos', 'dos']),
  Plataforma('PC', ['pc (microsoft windows)', 'microsoft windows', 'pc windows', 'windows', 'pc cd-rom', 'pc']),
  Plataforma('Atari 2600', ['atari 2600', 'atari vcs'], extensiones: ['a26'], ss: 26),
  Plataforma('Atari Lynx', ['atari lynx', 'lynx'], extensiones: ['lnx']),
  Plataforma('PC Engine', ['turbografx-16', 'turbografx 16', 'pc engine', 'pc-engine'], extensiones: ['pce']),
  Plataforma('Neo Geo Pocket Color', ['neo geo pocket color', 'neogeo pocket color'], extensiones: ['ngc']),
  Plataforma('Neo Geo Pocket', ['neo geo pocket', 'neogeo pocket'], extensiones: ['ngp']),
  Plataforma('Neo Geo', ['neo geo aes', 'neo geo mvs', 'neo geo', 'neogeo', 'neo-geo'], ss: 142),
  Plataforma('WonderSwan Color', ['wonderswan color'], extensiones: ['wsc']),
  Plataforma('WonderSwan', ['wonderswan'], extensiones: ['ws']),
  Plataforma('Amstrad CPC', ['amstrad cpc', 'cpc'], extensiones: ['cdt']),
  Plataforma('ZX Spectrum', ['zx spectrum', 'sinclair zx spectrum', 'spectrum'], extensiones: ['tzx', 'z80']),
  Plataforma('MSX', ['msx2', 'msx'], extensiones: ['mx1', 'mx2']),
  Plataforma('Commodore 64', ['commodore 64', 'c64'], extensiones: ['d64', 't64', 'prg', 'crt']),
  Plataforma('Amiga', ['commodore amiga', 'amiga'], extensiones: ['adf', 'ipf']),
  Plataforma('Arcade', [
    'arcade',
    'mame',
    'fbneo',
    'fba',
    'finalburn',
    'final burn',
    'recreativas',
    'recreativa',
    'maquinas recreativas',
  ], ss: 75),
];

/// Extensiones de ROM e imágenes de juegos (las que no dicen la consola, como .iso o .chd, no están: las tienen
/// también otras cosas; en esas, el menú sale si la carpeta tiene ROM claras).
final extensionesJuego = {
  for (final p in plataformas) ...p.extensiones,
  'chd', 'rvz', 'wbfs', 'cso', // imágenes de disco propias de juegos
};

bool esExtensionJuego(String ext) => extensionesJuego.contains(ext.toLowerCase().replaceFirst('.', ''));

/// La plataforma que dice la extensión de un archivo (null si no lo dice).
Plataforma? plataformaDeExtension(String ext) {
  final e = ext.toLowerCase().replaceFirst('.', '');
  for (final p in plataformas) {
    if (p.extensiones.contains(e)) return p;
  }
  return null;
}

/// La plataforma que nombra un texto («Sony PlayStation 2», «PS2», «Nintendo Wii»…), o null. Se miran primero los
/// nombres más largos, para que «PlayStation 2» no se quede en «PlayStation».
Plataforma? plataformaDeTexto(String texto) {
  final t = ' ${normalizarTitulo(texto.replaceAll('|', ' '))} ';
  if (t.trim().isEmpty) return null;
  Plataforma? mejor;
  var largo = 0;
  for (final p in plataformas) {
    for (final a in [p.nombre, ...p.alias]) {
      final n = normalizarTitulo(a);
      if (n.length > largo && t.contains(' $n ')) {
        mejor = p;
        largo = n.length;
      }
    }
  }
  return mejor;
}

/// La consola con la que se añade al catálogo un juego que sale para [plataformasJuego] (una o varias, separadas
/// por comas, como las dan las bases): la [buscada] si el juego sale para ella; si no, la primera.
String plataformaParaAnadir(String plataformasJuego, String buscada) {
  final partes = [
    for (final x in plataformasJuego.split(','))
      if (x.trim().isNotEmpty) x.trim(),
  ];
  if (partes.isEmpty) return '';
  final b = plataformaDeTexto(buscada);
  if (b != null) {
    for (final x in partes) {
      if (plataformaDeTexto(x)?.nombre == b.nombre) return b.nombre;
    }
  }
  return plataformaDeTexto(partes.first)?.nombre ?? partes.first;
}

/// Líneas de las cajas de juegos que no son el título: la consola sola («PlayStation®2», «NINTENDO DS™», «Only for
/// Wii»), la edad (PEGI, ESRB, USK, «+12», «12+»), jugadores, «Compatible con…», marcas registradas, avisos…
bool esLineaTecnicaJuego(String linea) {
  final l = linea.trim();
  if (l.isEmpty) return true;
  final u = l.toUpperCase();
  if (RegExp(
    r'\bPEGI\b|\bESRB\b|\bUSK\b|\bCERO\b|^\+?\d{1,2}\+?$|\bJUGADORES?\b|\bPLAYERS?\b|COMPATIBLE|'
    r'\bONLINE\b|MEMORY CARD|TARJETA DE MEMORIA|\bBLOQUES?\b|\bBLOCKS?\b|DUALSHOCK|VIBRACI[ÓO]N|VIBRATION|'
    r'\bHDTV\b|\b(720|1080)[PI]\b|\bONLY FOR\b|S[ÓO]LO PARA|\bLICENSED\b|\bLICENCIA\b|\bTM\b|™|®|©|'
    r'\bCD-ROM\b|\bDVD-ROM\b|\bBLU-RAY DISC\b|\bPAL\b|\bNTSC\b|\bDISCO? \d|\bDISC \d',
  ).hasMatch(u)) {
    // «Pokémon™ Rojo» con ™ es título: solo se quita si, sin las marcas, queda la consola o nada.
    final sin = l.replaceAll(RegExp(r'[™®©]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final soloMarcas = RegExp(r'[™®©]').hasMatch(l) && !RegExp(r'[™®©]').hasMatch(sin);
    if (!soloMarcas || sin.isEmpty || esLineaTecnicaJuego(sin)) return true;
    return false;
  }
  // La consola sola (con alguna palabra de más como mucho: «Nintendo DS Lite», «For PlayStation 2»).
  final p = plataformaDeTexto(l);
  if (p != null) {
    final resto = palabrasClave(l).where((w) {
      for (final a in [p.nombre, ...p.alias]) {
        if (normalizarTitulo(a).split(' ').contains(w)) return false;
      }
      return !{'for', 'para', 'only', 'solo', 'nintendo', 'sony', 'sega', 'microsoft', 'lite', 'edition'}.contains(w);
    });
    if (resto.length <= 1) return true;
  }
  return false;
}

/// Una línea que es solo el nombre de la editora o la desarrolladora («LUCASARTS», «LucasArts-», «Electronic Arts»,
/// «Ubisoft»…): en la caja va en letras grandes, pero no es el título (portable n276: salía «LUCASARTS» y daba sus
/// recopilatorios en vez de «Escape from Monkey Island»).
bool esEditoraJuego(String linea) {
  final t = linea.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty) return false;
  return RegExp(
    r'^(lucas ?arts|lucasfilm games|sierra( on ?line)?|electronic arts|ea( sports| games)?|ubi ?soft|activision|'
    r'konami|capcom|sega|nintendo|sony( computer entertainment| interactive entertainment)?|microsoft( game studios)?|'
    r'square ?enix|square|enix|namco( bandai)?|bandai namco|bandai|taito|atari|infogrames|eidos( interactive)?|'
    r'thq|take ?2|take two|2k( games)?|rockstar( games)?|bethesda( softworks)?|blizzard( entertainment)?|'
    r'virgin( interactive)?|psygnosis|codemasters|dinamic( multimedia)?|topo soft|opera soft|ocean|'
    r'hudson( soft)?|snk|tecmo|koei|acclaim|midway|interplay|westwood|origin|microprose|gremlin|'
    r'dro soft|friendware|proein|zeta multimedia|erbe|planeta de agostini|fx interactive)( presenta| presents)?$',
  ).hasMatch(t);
}

/// Arcade y Neo Geo: sus juegos van en un .zip con el nombre corto de MAME («mslug.zip» = Metal Slug).
bool esPlataformaArcade(String texto) {
  final p = plataformaDeTexto(texto)?.nombre;
  return p == 'Arcade' || p == 'Neo Geo';
}

/// «mslug», «kof98», «sf2ce»: el nombre corto de un juego de MAME (minúsculas, cifras y _, sin espacios).
bool esNombreCortoArcade(String t) => RegExp(r'^[a-z0-9_]{2,16}$').hasMatch(t);

/// Extensiones de los juegos de arcade y Neo Geo (comprimidos con varias ROM dentro).
const extensionesArcade = {'zip', '7z'};

/// La plataforma que dicen los nombres de las carpetas, de la más cercana a la más lejana («Roms/MAME» → Arcade).
Plataforma? plataformaDeCarpetas(Iterable<String> nombres) {
  for (final n in nombres) {
    final p = plataformaDeTexto(n);
    if (p != null) return p;
  }
  return null;
}

/// El nombre corto de MAME que se puede preguntar a ScreenScraper, o null: el del archivo de la ROM (.zip o .7z),
/// o el título escrito si la consola es arcade o Neo Geo. Sin consola, solo si viene de un archivo.
String? nombreCortoArcade(ConsultaJuego c) {
  String? corto;
  if (c.nombreArchivo.isNotEmpty) {
    final i = c.nombreArchivo.lastIndexOf('.');
    if (i <= 0 || !extensionesArcade.contains(c.nombreArchivo.substring(i + 1).toLowerCase())) return null;
    corto = c.nombreArchivo.substring(0, i);
  } else {
    corto = c.titulo.trim();
  }
  if (!esNombreCortoArcade(corto)) return null;
  if (c.plataforma.trim().isEmpty) return c.nombreArchivo.isNotEmpty ? corto : null;
  return esPlataformaArcade(c.plataforma) ? corto : null;
}

/// Nombre normalizado de la plataforma de [texto] (el suyo si no se reconoce), para comparar.
String _clavePlataforma(String texto) => plataformaDeTexto(texto)?.nombre ?? normalizarTitulo(texto);

// --- El juego ------------------------------------------------------------------------------------------------

class Juego {
  Juego({
    this.titulo = '',
    this.plataforma = '',
    this.fecha = '',
    this.editora = '',
    this.desarrolladora = '',
    this.jugadores = '',
    this.descripcion = '',
    this.portada = '',
    this.portadaGrande = '',
    this.region = '',
    this.clasificacion = '',
    this.depositoLegal = '',
    this.codigoBarras = '',
    this.nombreOficial = '',
    this.generos = const [],
    Map<BaseJuegos, String>? enlaces,
  }) : enlaces = enlaces ?? {};

  String titulo, plataforma, fecha, editora, desarrolladora, jugadores, descripcion, region, clasificacion;
  String depositoLegal, codigoBarras;

  /// Nombre de la ROM en No-Intro o Redump (si se reconoció por sus huellas).
  String nombreOficial;

  /// Carátula pequeña (para la lista) y grande (para la ficha y para guardarla); '' si no hay.
  String portada, portadaGrande;
  List<String> generos;

  /// Página del juego en cada base que lo ha dado.
  final Map<BaseJuegos, String> enlaces;

  String get anio => RegExp(r'\b(19[5-9]\d|20\d\d)\b').firstMatch(fecha)?.group(1) ?? '';

  /// Con lo que importa: título, plataforma, año, carátula y editora o desarrolladora.
  bool get completo =>
      titulo.isNotEmpty &&
      plataforma.isNotEmpty &&
      anio.isNotEmpty &&
      portada.isNotEmpty &&
      (editora.isNotEmpty || desarrolladora.isNotEmpty);

  /// «Título (Plataforma, Año)»: para los nombres de los informes y de la carátula guardada.
  String get nombre {
    final extra = [if (plataforma.isNotEmpty) plataforma, if (anio.isNotEmpty) anio];
    return extra.isEmpty ? titulo : '$titulo (${extra.join(', ')})';
  }

  /// Para no repetir el mismo juego que dan dos bases: título y plataforma normalizados.
  String get clave => '${normalizarTitulo(titulo)}|${plataforma.isEmpty ? '' : _clavePlataforma(plataforma)}';

  /// Completa los datos que faltan con los de [o] (el mismo juego según otra base).
  void completarCon(Juego o) {
    if (titulo.isEmpty) titulo = o.titulo;
    if (plataforma.isEmpty) plataforma = o.plataforma;
    if (anio.isEmpty && o.fecha.isNotEmpty) fecha = o.fecha;
    if (editora.isEmpty) editora = o.editora;
    if (desarrolladora.isEmpty) desarrolladora = o.desarrolladora;
    if (jugadores.isEmpty) jugadores = o.jugadores;
    if (descripcion.isEmpty) descripcion = o.descripcion;
    if (portada.isEmpty) portada = o.portada;
    if (portadaGrande.isEmpty) portadaGrande = o.portadaGrande;
    if (region.isEmpty) region = o.region;
    if (clasificacion.isEmpty) clasificacion = o.clasificacion;
    if (depositoLegal.isEmpty) depositoLegal = o.depositoLegal;
    if (codigoBarras.isEmpty) codigoBarras = o.codigoBarras;
    if (nombreOficial.isEmpty) nombreOficial = o.nombreOficial;
    if (generos.isEmpty) generos = o.generos;
    o.enlaces.forEach((k, v) => enlaces.putIfAbsent(k, () => v));
  }

  /// Los datos para la ficha y los informes, en orden y sin los vacíos.
  List<(String, String)> get datos => [
    (tr('Título'), titulo),
    if (plataforma.isNotEmpty) (tr('Plataforma'), plataforma),
    if (fecha.isNotEmpty) (tr('Fecha de salida'), fecha),
    if (editora.isNotEmpty) (tr('Editora'), editora),
    if (desarrolladora.isNotEmpty) (tr('Desarrolladora'), desarrolladora),
    if (generos.isNotEmpty) (tr('Género'), generos.take(6).join(', ')),
    if (jugadores.isNotEmpty) (tr('Jugadores'), jugadores),
    if (clasificacion.isNotEmpty) (tr('Clasificación por edades'), clasificacion),
    if (region.isNotEmpty) (tr('Región'), region),
    if (nombreOficial.isNotEmpty) (tr('Nombre en No-Intro o Redump'), nombreOficial),
    if (codigoBarras.isNotEmpty) (tr('Código de barras'), codigoBarras),
    if (depositoLegal.isNotEmpty) (tr('Depósito legal'), depositoLegal),
    (
      tr('Datos de'),
      [
        for (final b in BaseJuegos.values)
          if (enlaces.containsKey(b)) b.nombre,
      ].join(', '),
    ),
  ];
}

// --- Red -----------------------------------------------------------------------------------------------------

typedef RespuestaJuegos = ({int codigo, String cuerpo});

/// Hace la petición (GET, o POST con [cuerpo]). Las pruebas la sustituyen (estas webs no se alcanzan aquí).
Future<RespuestaJuegos> Function(Uri uri, {Map<String, String> cabeceras, String? cuerpo}) peticionJuegos =
    _peticionRed;

Future<RespuestaJuegos> _peticionRed(Uri uri, {Map<String, String> cabeceras = const {}, String? cuerpo}) async {
  final cliente = await clienteHttp();
  try {
    final pet = cuerpo == null ? await cliente.getUrl(uri) : await cliente.postUrl(uri);
    pet.headers
      ..set(HttpHeaders.userAgentHeader, 'TotalTeca/1.1.0 (+https://github.com/K4rnyx-lab/TotalTeca)')
      ..set(HttpHeaders.acceptHeader, 'application/json');
    cabeceras.forEach(pet.headers.set);
    if (cuerpo != null) pet.add(utf8.encode(cuerpo));
    // Con muchas bases en cadena, una que no contesta no puede tener la ventana parada mucho rato.
    final resp = await pet.close().timeout(const Duration(seconds: 12));
    final texto = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 20));
    return (codigo: resp.statusCode, cuerpo: texto);
  } finally {
    cliente.close(force: true);
  }
}

String get sinConexionJuegos =>
    tr('No se puede conectar con las bases de juegos. Comprueba la conexión a Internet y vuelve a intentarlo.');

/// Una base no acepta la clave (401/403).
class ClaveRechazada implements Exception {
  const ClaveRechazada(this.base);
  final BaseJuegos base;
}

/// Una base no deja hacer más búsquedas por ahora (429, o 430/431 de ScreenScraper: cupo del día).
class LimiteJuegos implements Exception {
  const LimiteJuegos(this.base);
  final BaseJuegos base;
}

Future<Object?> _json(BaseJuegos b, Uri uri, {Map<String, String> cabeceras = const {}, String? cuerpo}) async {
  // Lo ya preguntado sale de la caché del aparato (ScreenScraper lo exige; ahorra el cupo de todas).
  final clave = claveCacheJuegos(uri, cuerpo: cuerpo);
  var r = respuestaGuardada(clave);
  if (r == null) {
    r = await peticionJuegos(uri, cabeceras: cabeceras, cuerpo: cuerpo);
    guardarRespuesta(clave, r.codigo, r.cuerpo);
  }
  if (r.codigo == 401 || r.codigo == 403) throw ClaveRechazada(b);
  if (r.codigo == 429 || r.codigo == 430 || r.codigo == 431) throw LimiteJuegos(b);
  if (r.codigo == 404) return null;
  if (r.codigo != 200) {
    throw tr('{base} no respondió bien (código {codigo}). Vuelve a intentarlo dentro de un rato.', {
      'base': b.nombre,
      'codigo': r.codigo,
    });
  }
  try {
    return jsonDecode(r.cuerpo);
  } catch (_) {
    // ScreenScraper contesta con texto («Erreur : Jeu non trouvée !») cuando no lo tiene.
    return null;
  }
}

String _t(Object? o) => o == null ? '' : (o is String ? o.trim() : '$o'.trim());

Map _m(Object? o) => o is Map ? o : const {};

List _l(Object? o) => o is List ? o : const [];

String _https(String url) => url.startsWith('http://') ? 'https://${url.substring(7)}' : url;

// --- ScreenScraper -------------------------------------------------------------------------------------------

/// Las regiones, en el orden en que se prefieren sus nombres y carátulas (las de España y Europa antes).
List<String> get _regiones =>
    enIngles ? ['us', 'wor', 'eu', 'uk', 'ss', 'es', 'jp'] : ['es', 'eu', 'wor', 'ss', 'us', 'uk', 'fr', 'jp'];

String get _idiomaSs => enIngles ? 'en' : 'es';

/// De una lista de textos por región ([{region, text}]) o idioma ([{langue, text}]), el de la preferida.
String _porRegion(Object? lista, {bool idioma = false}) {
  final l = _l(lista).whereType<Map>().toList();
  if (l.isEmpty) return '';
  final orden = idioma ? [_idiomaSs, 'en', 'es', 'fr'] : _regiones;
  for (final r in orden) {
    for (final x in l) {
      if (_t(x[idioma ? 'langue' : 'region']) == r && _t(x['text']).isNotEmpty) return _t(x['text']);
    }
  }
  return _t(l.first['text']);
}

Map<String, String> _paramsSs(ClavesJuegos k) => {
  'devid': k.ssDevId.trim(),
  'devpassword': k.ssDevClave.trim(),
  'softname': 'TotalTeca',
  'output': 'json',
  if (k.ssUsuario.trim().isNotEmpty) 'ssid': k.ssUsuario.trim(),
  if (k.ssClave.trim().isNotEmpty) 'sspassword': k.ssClave.trim(),
};

Juego? _ssDeJuego(Map j) {
  final titulo = _porRegion(j['noms']);
  if (titulo.isEmpty) return null;
  final id = _t(j['id']);
  final medios = _l(j['medias']).whereType<Map>().toList();
  String medio(List<String> tipos) {
    for (final tipo in tipos) {
      for (final r in _regiones) {
        for (final m in medios) {
          if (_t(m['type']) == tipo && _t(m['region']) == r && _t(m['url']).isNotEmpty) return _https(_t(m['url']));
        }
      }
      for (final m in medios) {
        if (_t(m['type']) == tipo && _t(m['url']).isNotEmpty) return _https(_t(m['url']));
      }
    }
    return '';
  }

  final caja = medio(['box-2D', 'box-3D', 'ss', 'sstitle']);
  return Juego(
    titulo: titulo,
    plataforma: _clavePlataformaVisible(_t(_m(j['systeme'])['text'])),
    fecha: _porRegion(j['dates']),
    editora: _t(_m(j['editeur'])['text']),
    desarrolladora: _t(_m(j['developpeur'])['text']),
    jugadores: _t(_m(j['joueurs'])['text']),
    descripcion: _porRegion(j['synopsis'], idioma: true),
    generos: [
      for (final g in _l(j['genres']).whereType<Map>())
        if (_porRegion(g['noms'], idioma: true) case final n when n.isNotEmpty) n,
    ],
    portada: caja,
    portadaGrande: caja,
    enlaces: {BaseJuegos.screenscraper: id.isEmpty ? '' : 'https://www.screenscraper.fr/gameinfos.php?gameid=$id'},
  );
}

/// El nombre de la plataforma como lo escribe TotalTeca («Megadrive» → «Mega Drive»), o el de la base.
String _clavePlataformaVisible(String texto) {
  final t = texto.trim();
  // Placas de recreativa con nombre propio en ScreenScraper («Gaelco», «CPS-2», «Naomi»…): se dice que es arcade
  // («Arcade (Gaelco)»), pedido por el usuario (P605 con la APK 26, «World Rally»).
  if (esPlacaArcade(t)) return 'Arcade ($t)';
  return plataformaDeTexto(t)?.nombre ?? t;
}

/// Nombre de una placa o sistema de recreativa (no una consola de casa).
bool esPlacaArcade(String t) => RegExp(
  r'^(gaelco|cps[\s-]?[123]|capcom play ?system|naomi|atomiswave|model [123]|sega (system|model|st-v|naomi|hikaru|triforce|chihiro|lindbergh)|system ?(1|16|18|24|32|c2)\b|taito|konami|irem|cave|pgm|igs|seta|toaplan|data east|psikyo|kaneko|nichibutsu|namco system|jaleco|midway|technos|nmk|tecmo|sammy|video system|visco|dynax|banpresto|zn-?[12]|triforce|hyper neo-?geo|neo-?geo mvs)',
  caseSensitive: false,
).hasMatch(t);

Future<List<Juego>> _screenscraper(ClavesJuegos k, String titulo) async {
  final j = await _json(
    BaseJuegos.screenscraper,
    Uri.https('api.screenscraper.fr', '/api2/jeuRecherche.php', {..._paramsSs(k), 'recherche': titulo}),
  );
  return [for (final x in _l(_m(_m(j)['response'])['jeux']).whereType<Map>()) ?_ssDeJuego(x)];
}

/// Por las huellas de la ROM (lo más seguro: es justo ese archivo).
Future<List<Juego>> _screenscraperPorHuella(ClavesJuegos k, ConsultaJuego c) async {
  final p = plataformaDeTexto(c.plataforma);
  final j = await _json(
    BaseJuegos.screenscraper,
    Uri.https('api.screenscraper.fr', '/api2/jeuInfos.php', {
      ..._paramsSs(k),
      'romtype': 'rom',
      if (c.crc32.isNotEmpty) 'crc': c.crc32.toUpperCase(),
      if (c.md5.isNotEmpty) 'md5': c.md5,
      if (c.sha1.isNotEmpty) 'sha1': c.sha1,
      if (c.tamano >= 0) 'romtaille': '${c.tamano}',
      if (c.nombreArchivo.isNotEmpty) 'romnom': c.nombreArchivo,
      if (p != null && p.ss > 0) 'systemeid': '${p.ss}',
    }),
  );
  final g = _ssDeJuego(_m(_m(_m(j)['response'])['jeu']));
  return g == null ? [] : [g];
}

/// Un juego de arcade o de Neo Geo por el nombre corto de su .zip (como lo reconocen MAME y FinalBurn Neo).
Future<List<Juego>> _screenscraperPorNombreArcade(ClavesJuegos k, String corto, int sistema) async {
  final j = await _json(
    BaseJuegos.screenscraper,
    Uri.https('api.screenscraper.fr', '/api2/jeuInfos.php', {
      ..._paramsSs(k),
      'romtype': 'rom',
      'romnom': '$corto.zip',
      'systemeid': '$sistema',
    }),
  );
  final g = _ssDeJuego(_m(_m(_m(j)['response'])['jeu']));
  return g == null ? [] : [g];
}

// --- IGDB (Twitch) -------------------------------------------------------------------------------------------

String _igdbToken = '';
DateTime _igdbCaduca = DateTime(2000);
String _igdbDe = '';

Future<String> _tokenIgdb(ClavesJuegos k) async {
  final de = '${k.igdbId}|${k.igdbSecreto}';
  if (_igdbToken.isNotEmpty && _igdbDe == de && DateTime.now().isBefore(_igdbCaduca)) return _igdbToken;
  final r = await peticionJuegos(
    Uri.https('id.twitch.tv', '/oauth2/token', {
      'client_id': k.igdbId.trim(),
      'client_secret': k.igdbSecreto.trim(),
      'grant_type': 'client_credentials',
    }),
    cuerpo: '',
  );
  // Twitch contesta 400 o 403 con el id o el secreto mal: es la clave.
  if (r.codigo == 400 || r.codigo == 401 || r.codigo == 403) throw const ClaveRechazada(BaseJuegos.igdb);
  if (r.codigo == 429) throw const LimiteJuegos(BaseJuegos.igdb);
  Object? j;
  try {
    j = jsonDecode(r.cuerpo);
  } catch (_) {}
  final t = _t(_m(j)['access_token']);
  if (t.isEmpty) throw const ClaveRechazada(BaseJuegos.igdb);
  _igdbToken = t;
  _igdbDe = de;
  final dura = int.tryParse(_t(_m(j)['expires_in'])) ?? 3600;
  _igdbCaduca = DateTime.now().add(Duration(seconds: dura - 120));
  return t;
}

/// Para las pruebas.
void olvidarTokenIgdb() => _igdbToken = '';

Juego? _igdbDeJuego(Map g) {
  final titulo = _t(g['name']);
  if (titulo.isEmpty) return null;
  final cover = _t(_m(g['cover'])['image_id']);
  final empresas = _l(g['involved_companies']).whereType<Map>().toList();
  String empresa(String rol) => [
    for (final e in empresas)
      if (e[rol] == true && _t(_m(e['company'])['name']).isNotEmpty) _t(_m(e['company'])['name']),
  ].take(3).join(', ');
  final segundos = int.tryParse(_t(g['first_release_date']));
  final fecha = segundos == null
      ? ''
      : DateTime.fromMillisecondsSinceEpoch(segundos * 1000, isUtc: true).toIso8601String().substring(0, 10);
  final plats = [
    for (final p in _l(g['platforms']).whereType<Map>())
      if (_t(p['name']).isNotEmpty) _clavePlataformaVisible(_t(p['name'])),
  ];
  return Juego(
    titulo: titulo,
    plataforma: plats.join(', '),
    fecha: fecha,
    editora: empresa('publisher'),
    desarrolladora: empresa('developer'),
    descripcion: _t(g['summary']),
    generos: [for (final x in _l(g['genres']).whereType<Map>()) _t(x['name'])],
    portada: cover.isEmpty ? '' : 'https://images.igdb.com/igdb/image/upload/t_cover_big/$cover.jpg',
    portadaGrande: cover.isEmpty ? '' : 'https://images.igdb.com/igdb/image/upload/t_1080p/$cover.jpg',
    enlaces: {BaseJuegos.igdb: _t(g['url'])},
  );
}

Future<List<Juego>> _igdb(ClavesJuegos k, String titulo) async {
  Future<Object?> pedir() async => _json(
    BaseJuegos.igdb,
    Uri.https('api.igdb.com', '/v4/games'),
    cabeceras: {
      'Client-ID': k.igdbId.trim(),
      'Authorization': 'Bearer ${await _tokenIgdb(k)}',
      'Content-Type': 'text/plain',
    },
    cuerpo:
        'search "${titulo.replaceAll('"', ' ')}"; '
        'fields name,first_release_date,platforms.name,involved_companies.company.name,involved_companies.publisher,'
        'involved_companies.developer,genres.name,summary,cover.image_id,url; limit 25;',
  );
  Object? j;
  try {
    j = await pedir();
  } on ClaveRechazada {
    // El permiso caducó: uno nuevo y otra vez.
    if (_igdbToken.isEmpty) rethrow;
    _igdbToken = '';
    j = await pedir();
  }
  return [for (final g in _l(j).whereType<Map>()) ?_igdbDeJuego(g)];
}

// --- TheGamesDB ----------------------------------------------------------------------------------------------

Map<String, String>? _generosTgdb;

Future<List<Juego>> _theGamesDb(ClavesJuegos k, String titulo) async {
  final j = _m(
    await _json(
      BaseJuegos.theGamesDb,
      Uri.https('api.thegamesdb.net', '/v1.1/Games/ByGameName', {
        'apikey': k.tgdbClave.trim(),
        'name': titulo,
        'fields': 'players,publishers,genres,overview,rating,platform',
        'include': 'boxart,platform',
      }),
    ),
  );
  final inc = _m(j['include']);
  final cajas = _m(inc['boxart']);
  final base = _m(cajas['base_url']);
  final urlPeq = _t(base['medium']).isNotEmpty ? _t(base['medium']) : _t(base['thumb']);
  final urlGrande = _t(base['original']);
  final datosCajas = _m(cajas['data']);
  final plats = _m(_m(inc['platform'])['data']);
  final juegos = _l(_m(j['data'])['games']).whereType<Map>().toList();
  if (juegos.isEmpty) return [];
  // Los géneros llegan como números: su nombre, una vez por sesión.
  if (_generosTgdb == null && juegos.any((g) => _l(g['genres']).isNotEmpty)) {
    try {
      final gj = _m(
        await _json(BaseJuegos.theGamesDb, Uri.https('api.thegamesdb.net', '/v1/Genres', {'apikey': k.tgdbClave})),
      );
      _generosTgdb = {
        for (final MapEntry(:key, :value) in _m(_m(gj['data'])['genres']).entries) '$key': _t(_m(value)['name']),
      };
    } catch (_) {
      _generosTgdb = {};
    }
  }
  return [
    for (final g in juegos)
      if (_t(g['game_title']).isNotEmpty)
        () {
          final id = _t(g['id']);
          final frente = [
            for (final c in _l(datosCajas[id]).whereType<Map>())
              if (_t(c['side']) == 'front') _t(c['filename']),
          ].firstOrNull;
          return Juego(
            titulo: _t(g['game_title']),
            plataforma: _clavePlataformaVisible(_t(_m(plats[_t(g['platform'])])['name'])),
            fecha: _t(g['release_date']),
            jugadores: _t(g['players']) == '0' ? '' : _t(g['players']),
            descripcion: _t(g['overview']),
            clasificacion: _t(g['rating']).toLowerCase().contains('not rated') ? '' : _t(g['rating']),
            generos: [
              for (final x in _l(g['genres']))
                if ((_generosTgdb ?? const {})['$x'] case final n? when n.isNotEmpty) n,
            ],
            portada: frente == null ? '' : '$urlPeq$frente',
            portadaGrande: frente == null ? '' : '$urlGrande$frente',
            enlaces: {BaseJuegos.theGamesDb: 'https://thegamesdb.net/game.php?id=$id'},
          );
        }(),
  ];
}

// --- RAWG ----------------------------------------------------------------------------------------------------

Juego _rawgDeJuego(Map g) => Juego(
  titulo: _t(g['name']),
  plataforma: [
    for (final p in _l(g['platforms']).whereType<Map>())
      if (_t(_m(p['platform'])['name']).isNotEmpty) _clavePlataformaVisible(_t(_m(p['platform'])['name'])),
  ].join(', '),
  fecha: _t(g['released']),
  descripcion: _t(g['description_raw']),
  clasificacion: _t(_m(g['esrb_rating'])['name']),
  editora: [for (final x in _l(g['publishers']).whereType<Map>()) _t(x['name'])].take(3).join(', '),
  desarrolladora: [for (final x in _l(g['developers']).whereType<Map>()) _t(x['name'])].take(3).join(', '),
  generos: [for (final x in _l(g['genres']).whereType<Map>()) _t(x['name'])],
  portada: _https(_t(g['background_image'])),
  portadaGrande: _https(_t(g['background_image'])),
  enlaces: {BaseJuegos.rawg: _t(g['slug']).isEmpty ? '' : 'https://rawg.io/games/${_t(g['slug'])}'},
);

Future<List<Juego>> _rawg(ClavesJuegos k, String titulo) async {
  final j = _m(
    await _json(
      BaseJuegos.rawg,
      Uri.https('api.rawg.io', '/api/games', {'key': k.rawgClave.trim(), 'search': titulo, 'page_size': '25'}),
    ),
  );
  return [
    for (final g in _l(j['results']).whereType<Map>())
      if (_t(g['name']).isNotEmpty) _rawgDeJuego(g),
  ];
}

/// La ficha completa de RAWG (descripción, editora, desarrolladora) del juego de esa página.
Future<Juego?> _rawgDetalle(ClavesJuegos k, String enlace) async {
  final slug = Uri.tryParse(enlace)?.pathSegments.lastOrNull ?? '';
  if (slug.isEmpty) return null;
  final j = await _json(BaseJuegos.rawg, Uri.https('api.rawg.io', '/api/games/$slug', {'key': k.rawgClave.trim()}));
  return j is Map && _t(j['name']).isNotEmpty ? _rawgDeJuego(j) : null;
}

// --- Biblioteca Nacional de España ---------------------------------------------------------------------------

Juego juegoDeFichaBne(FichaBne f) => Juego(
  titulo: f.titulo,
  plataforma: plataformaDeTexto('${f.sistema} ${f.formato} ${f.titulo}')?.nombre ?? '',
  fecha: f.anio,
  editora: f.sello,
  desarrolladora: f.artista,
  depositoLegal: f.depositoLegal,
  codigoBarras: f.codigoBarras,
  enlaces: {BaseJuegos.bne: f.depositoLegal.isEmpty ? '' : f.enlace},
);

Future<List<Juego>> _bne(String titulo) async => [
  for (final f in await buscarEnBnePorTitulo(titulo, tipos: 'm', soloTipos: true)) juegoDeFichaBne(f),
];

// --- Búsqueda ------------------------------------------------------------------------------------------------

class ConsultaJuego {
  const ConsultaJuego({
    this.titulo = '',
    this.plataforma = '',
    this.codigo = '',
    this.depositoLegal = '',
    this.crc32 = '',
    this.md5 = '',
    this.sha1 = '',
    this.tamano = -1,
    this.nombreArchivo = '',
  });
  final String titulo, plataforma, codigo, depositoLegal, crc32, md5, sha1, nombreArchivo;
  final int tamano;
  bool get conHuellas => crc32.isNotEmpty || md5.isNotEmpty || sha1.isNotEmpty;
  bool get vacia => titulo.trim().isEmpty && codigo.trim().isEmpty && depositoLegal.trim().isEmpty && !conHuellas;

  ConsultaJuego con({String? titulo, String? plataforma}) => ConsultaJuego(
    titulo: titulo ?? this.titulo,
    plataforma: plataforma ?? this.plataforma,
    codigo: codigo,
    depositoLegal: depositoLegal,
    crc32: crc32,
    md5: md5,
    sha1: sha1,
    tamano: tamano,
    nombreArchivo: nombreArchivo,
  );
}

class BusquedaJuegos {
  BusquedaJuegos(
    this.juegos, {
    this.consultadas = const {},
    this.sinClave = const {},
    this.claveMal = const {},
    this.limite = const {},
    this.problema = '',
    this.tituloDe = '',
    this.titulo = '',
    this.porHuella = false,
  });
  final List<Juego> juegos;

  /// Bases ya consultadas; las que no tienen clave; las que no aceptaron la suya; las que no dejan buscar más hoy.
  final Set<BaseJuegos> consultadas, sinClave, claveMal, limite;
  final String problema;

  /// Si el título salió del código de barras o del Depósito Legal: de qué base y cuál.
  final String tituloDe, titulo;

  /// Encontrado por las huellas de la ROM (es justo ese archivo).
  final bool porHuella;

  /// Quedan bases por preguntar y hay con qué: las que faltan solo buscan por el título, así que sin título (un
  /// código de barras que ninguna base conoce) no hay nada más que buscar (A55 con la APK 27: «Buscar en más bases»
  /// no hacía nada).
  bool get quedanBases =>
      titulo.trim().isNotEmpty && BaseJuegos.values.any((b) => !consultadas.contains(b) && !sinClave.contains(b));
}

/// Junta [nuevos] a [lista] sin repetir: el que ya estaba se completa con los datos del nuevo.
void _juntar(List<Juego> lista, List<Juego> nuevos) {
  for (final n in nuevos) {
    final i = lista.indexWhere((l) => l.clave == n.clave);
    if (i >= 0) {
      lista[i].completarCon(n);
    } else {
      lista.add(n);
    }
  }
}

/// Pone primero los de la plataforma buscada (si se dio) y, a igualdad, los que más se parecen al título.
List<Juego> _ordenar(List<Juego> l, ConsultaJuego c) {
  final buscada = c.plataforma.trim().isEmpty ? '' : _clavePlataforma(c.plataforma);
  final palabras = palabrasClave(c.titulo).toSet();
  int puntos(Juego j) {
    var p = 0;
    if (buscada.isNotEmpty) {
      final ps = j.plataforma.split(',').map(_clavePlataforma);
      if (ps.contains(buscada) ||
          (esPlataformaArcade(c.plataforma) &&
              j.plataforma.split(',').any((x) => esPlataformaArcade(x) || esPlacaArcade(x.trim())))) {
        p += 100;
      }
    }
    final suyas = palabrasClave(j.titulo).toSet();
    if (palabras.isNotEmpty) {
      p += (40 * suyas.intersection(palabras).length / palabras.length).round();
      if (normalizarTitulo(j.titulo) == normalizarTitulo(c.titulo)) p += 20;
      p -= (suyas.difference(palabras).length * 2).clamp(0, 10);
    }
    return p;
  }

  // A igualdad, primero el más antiguo: el original va antes que los piratas y las versiones de aficionados
  // («Super Mario World» de 1992 antes que el de Mega Drive de 1996). Sin año, al final.
  int anio(Juego j) => int.tryParse(j.anio) ?? 9999;
  final orden = [for (var i = 0; i < l.length; i++) (i, l[i], puntos(l[i]))];
  orden.sort((a, b) {
    if (b.$3 != a.$3) return b.$3.compareTo(a.$3);
    final d = anio(a.$2).compareTo(anio(b.$2));
    return d != 0 ? d : a.$1.compareTo(b.$1);
  });
  return [for (final x in orden) x.$2];
}

Future<List<Juego>> _preguntar(BaseJuegos b, ClavesJuegos k, String titulo) => switch (b) {
  BaseJuegos.screenscraper => _screenscraper(k, titulo),
  BaseJuegos.igdb => _igdb(k, titulo),
  BaseJuegos.theGamesDb => _theGamesDb(k, titulo),
  BaseJuegos.rawg => _rawg(k, titulo),
  BaseJuegos.bne => _bne(titulo),
};

/// Quita del nombre de un producto (UPCitemdb) lo que no es el título: la consola, «(Nintendo Wii)», «- PAL»…
String limpiarTituloJuego(String t) {
  var s = t.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ');
  final p = plataformaDeTexto(s);
  if (p != null) {
    for (final a in [p.nombre, ...p.alias]..sort((x, y) => y.length.compareTo(x.length))) {
      s = s.replaceAll(RegExp('\\b${RegExp.escape(a)}\\b', caseSensitive: false), ' ');
    }
  }
  s = s
      .replaceAll(
        RegExp(
          r'\b(sony|nintendo|sega|microsoft|pal|ntsc|esp|spa|uk|eu|game|video ?game|edition|edici[oó]n)\b',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'^[\s\-–:/,]+|[\s\-–:/,]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return s.isEmpty ? t.trim() : s;
}

/// El título (y la consola) de un código de barras de la caja: la BNE (si es un juego) o UPCitemdb. null si ninguna
/// lo tiene.
Future<({String titulo, String plataforma, String base, Juego? juego})?> juegoPorCodigo(String codigo) async {
  final c = codigo.replaceAll(RegExp(r'\D'), '');
  if (c.length != 12 && c.length != 13) return null;
  try {
    final f = await fichaPorCodigoBarras(c);
    if (f != null && f.esJuego) {
      final j = juegoDeFichaBne(f);
      return (titulo: j.titulo, plataforma: j.plataforma, base: BaseJuegos.bne.nombre, juego: j);
    }
  } catch (_) {}
  try {
    final r = await peticionProducto(Uri.https('api.upcitemdb.com', '/prod/trial/lookup', {'upc': c}), const {});
    if (r.codigo == 200) {
      final j = jsonDecode(r.cuerpo);
      for (final it in _l(_m(j)['items']).whereType<Map>()) {
        final titulo = _t(it['title']);
        if (titulo.isEmpty) continue;
        final plat = plataformaDeTexto('$titulo ${_t(it['category'])} ${_t(it['description'])}')?.nombre ?? '';
        return (titulo: limpiarTituloJuego(titulo), plataforma: plat, base: 'UPCitemdb', juego: null);
      }
    }
  } catch (_) {}
  return null;
}

/// Busca el juego, en orden: por las huellas de la ROM (ScreenScraper), por el Depósito Legal (BNE), por el código de
/// barras (su título, de la BNE o UPCitemdb) y por el título en las bases. Con [todas] = false se para en la primera
/// base que da algo. Con [anterior], se pregunta solo a las que faltan y se junta con lo que ya había («Buscar en
/// más bases»). Nunca lanza.
Future<BusquedaJuegos> buscarJuegos(
  ConsultaJuego c, {
  ClavesJuegos? claves,
  bool todas = false,
  BusquedaJuegos? anterior,
  void Function(String base)? alMirar,
}) async {
  final k = claves ?? clavesJuegosActuales();
  void mirando(BaseJuegos b) => alMirar?.call(b.nombre);
  final lista = [...?anterior?.juegos];
  final consultadas = {...?anterior?.consultadas};
  final arcadeSinConsola = <Juego>[];
  final sinClave = <BaseJuegos>{}, claveMal = {...?anterior?.claveMal}, limite = {...?anterior?.limite};
  final problemas = <String>[];
  var tituloDe = anterior?.tituloDe ?? '', titulo = anterior?.titulo ?? c.titulo.trim();
  var plataforma = c.plataforma.trim();
  var porHuella = anterior?.porHuella ?? false;
  for (final b in BaseJuegos.values) {
    if (!k.tiene(b)) sinClave.add(b);
  }

  Future<void> probar(Future<void> Function() f) async {
    try {
      await f();
    } on ClaveRechazada catch (e) {
      claveMal.add(e.base);
    } on LimiteJuegos catch (e) {
      limite.add(e.base);
    } on SocketException {
      problemas.add(sinConexionJuegos);
    } on HandshakeException {
      problemas.add(sinConexionJuegos);
    } catch (e) {
      problemas.add(e is String ? e : '$e');
    }
  }

  if (anterior == null) {
    // 1. Las huellas: es justo ese archivo.
    if (c.conHuellas && k.tiene(BaseJuegos.screenscraper)) {
      mirando(BaseJuegos.screenscraper);
      await probar(() async {
        final r = await _screenscraperPorHuella(k, c);
        if (r.isNotEmpty) {
          porHuella = true;
          _juntar(lista, r);
        }
      });
    }
    // 1b. Arcade y Neo Geo: el nombre corto del .zip («mslug») da el título completo («Metal Slug»).
    var corto = nombreCortoArcade(c);
    // La lista de MAME y FinalBurn Neo que lleva el programa da el título sin conexión ni claves («thoop» →
    // «Thunder Hoop»): con él se pregunta a las demás bases.
    if (lista.isEmpty && corto != null && (titulo.isEmpty || titulo.toLowerCase() == corto.toLowerCase())) {
      final a = await juegoArcade(corto);
      if (a != null) {
        titulo = tituloArcadeLimpio(a.titulo);
        tituloDe = baseNombresArcade;
        if (plataforma.isEmpty || esPlataformaArcade(plataforma)) plataforma = a.neoGeo ? 'Neo Geo' : 'Arcade';
      }
    }
    // 1c. Arcade y Neo Geo por el título escrito («World Rally» con consola Arcade, o sin consola): la lista da su
    // nombre corto («wrally») y ScreenScraper lo da por él (buscando por el título no siempre sale).
    var cortoDeTitulo = false;
    if (corto == null &&
        lista.isEmpty &&
        titulo.isNotEmpty &&
        (plataforma.isEmpty || esPlataformaArcade(plataforma)) &&
        k.tiene(BaseJuegos.screenscraper)) {
      // También sin consola, el título que empieza por lo escrito («World Rally» → «World Rally Championship»): ese
      // resultado solo se añade a los demás (P605 con la APK 29: sin consola no salía el de recreativa).
      corto = await cortoArcadeDeTitulo(titulo, normalizarTitulo, empiezaPor: true);
      cortoDeTitulo = corto != null;
    }
    if (lista.isEmpty && corto != null && k.tiene(BaseJuegos.screenscraper)) {
      final sistemas = plataformaDeTexto(plataforma)?.nombre == 'Neo Geo' ? [142, 75] : [75, 142];
      mirando(BaseJuegos.screenscraper);
      for (final s in sistemas) {
        var hallado = false;
        await probar(() async {
          final r = await _screenscraperPorNombreArcade(k, corto!, s);
          if (r.isNotEmpty && cortoDeTitulo && plataforma.isEmpty) {
            // Sin consola puede ser otro juego del mismo nombre: el de arcade va entre los demás, sin parar.
            hallado = true;
            arcadeSinConsola.addAll(r);
          } else if (r.isNotEmpty) {
            hallado = true;
            _juntar(lista, r);
            titulo = r.first.titulo;
            tituloDe = BaseJuegos.screenscraper.nombre;
            if (plataforma.isEmpty || esPlataformaArcade(plataforma)) plataforma = r.first.plataforma;
            consultadas.add(BaseJuegos.screenscraper);
          }
        });
        if (hallado) break;
      }
    }
    // 2. El Depósito Legal (ediciones de España): la BNE da la ficha de esa edición.
    if (lista.isEmpty && c.depositoLegal.trim().isNotEmpty) {
      mirando(BaseJuegos.bne);
      await probar(() async {
        final fs = await buscarPorDepositoLegal(c.depositoLegal, tipos: 'm');
        final f = fs.where((x) => x.esJuego).firstOrNull;
        if (f != null) {
          final j = juegoDeFichaBne(f);
          _juntar(lista, [j]);
          if (titulo.isEmpty) {
            titulo = j.titulo;
            tituloDe = BaseJuegos.bne.nombre;
          }
          if (plataforma.isEmpty) plataforma = j.plataforma;
        }
      });
    }
    // 3. El código de barras: su título (TheGamesDB, IGDB y RAWG no buscan por código).
    if (c.codigo.trim().isNotEmpty) {
      alMirar?.call(tr('las bases de códigos de barras'));
      final p = await juegoPorCodigo(c.codigo);
      if (p != null) {
        if (titulo.isEmpty || titulo == anterior?.titulo) {
          titulo = p.titulo;
          tituloDe = p.base;
        }
        if (plataforma.isEmpty) plataforma = p.plataforma;
        if (p.juego != null) _juntar(lista, [p.juego!..codigoBarras = c.codigo.replaceAll(RegExp(r'\D'), '')]);
      }
    }
  }
  // 4. Por el título, base a base.
  final cc = c.con(titulo: titulo, plataforma: plataforma);
  if (titulo.isNotEmpty && !porHuella) {
    for (final b in BaseJuegos.values) {
      if (consultadas.contains(b) || sinClave.contains(b)) continue;
      final antes = lista.length;
      if (!todas && anterior == null && lista.any((j) => !j.enlaces.containsKey(BaseJuegos.bne) || j.completo)) {
        break;
      }
      mirando(b);
      await probar(() async {
        var r = await _preguntar(b, k, titulo);
        // Sin nada: con menos palabras (los nombres de las cajas y de los archivos llevan de más).
        final clave = palabrasClave(titulo);
        if (r.isEmpty && clave.length > 2) r = await _preguntar(b, k, clave.take(3).join(' '));
        _juntar(lista, r);
      });
      consultadas.add(b);
      // La BNE da poco (sin carátula): si solo está ella, se sigue preguntando.
      if (lista.length > antes && b != BaseJuegos.bne && !todas && anterior == null) break;
    }
  }
  _juntar(lista, arcadeSinConsola);
  return BusquedaJuegos(
    _ordenar(lista, cc),
    consultadas: consultadas,
    sinClave: sinClave,
    claveMal: claveMal,
    limite: limite,
    problema: lista.isEmpty && problemas.isNotEmpty ? problemas.toSet().join(' ') : '',
    tituloDe: tituloDe,
    titulo: titulo,
    porHuella: porHuella,
  );
}

/// Completa un juego elegido de la lista con los datos de las demás bases (el mismo título y plataforma), hasta que
/// esté completo o, con [todas], con todas. Devuelve el mismo juego, completado.
Future<Juego> completarJuego(Juego j, {ClavesJuegos? claves, bool todas = false}) async {
  final k = claves ?? clavesJuegosActuales();
  // RAWG da la descripción, la editora y la desarrolladora solo en la ficha.
  if (j.enlaces[BaseJuegos.rawg] case final e? when k.tiene(BaseJuegos.rawg) && j.descripcion.isEmpty) {
    try {
      final d = await _rawgDetalle(k, e);
      if (d != null) j.completarCon(d);
    } catch (_) {}
  }
  final plat = j.plataforma.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
  for (final b in BaseJuegos.values) {
    if (j.enlaces.containsKey(b) || !k.tiene(b)) continue;
    if (!todas && j.completo) break;
    try {
      final r = await _preguntar(b, k, j.titulo);
      final mismo = r.where((o) {
        if (normalizarTitulo(o.titulo) != normalizarTitulo(j.titulo)) return false;
        if (plat.isEmpty || o.plataforma.isEmpty) return true;
        final suyas = o.plataforma.split(',').map(_clavePlataforma).toSet();
        return plat.map(_clavePlataforma).any(suyas.contains);
      }).firstOrNull;
      if (mismo != null) {
        // Si la base lista varias consolas, se queda la del juego elegido.
        final suya = mismo.plataforma;
        if (plat.length == 1) mismo.plataforma = plat.first;
        j.completarCon(mismo);
        mismo.plataforma = suya;
      }
    } catch (_) {
      // Sin esa base, con lo que haya.
    }
  }
  return j;
}

/// Lo que se propone buscar a partir del nombre de un archivo o carpeta de juego: el título sin las marcas de
/// No-Intro y Redump («(Europe)», «(Rev 1)», «[!]», «(Disc 1)»…), la consola por la extensión y la región.
({String titulo, String plataforma, String region}) consultaJuegoDeNombre(String nombre, {bool esArchivo = false}) {
  var t = nombre.trim();
  var plataforma = '';
  if (esArchivo) {
    final i = t.lastIndexOf('.');
    if (i > 0 && t.length - i <= 6) {
      final ext = t.substring(i + 1).toLowerCase();
      plataforma = plataformaDeExtension(ext)?.nombre ?? '';
      t = t.substring(0, i);
      // «mslug.zip»: el nombre corto de MAME se deja tal cual (ScreenScraper lo reconoce así).
      if (extensionesArcade.contains(ext) && esNombreCortoArcade(t)) return (titulo: t, plataforma: '', region: '');
    }
  }
  const regiones = {
    'europe': 'Europa',
    'spain': 'España',
    'usa': 'EE. UU.',
    'japan': 'Japón',
    'world': 'Mundial',
    'france': 'Francia',
    'germany': 'Alemania',
    'italy': 'Italia',
    'uk': 'Reino Unido',
  };
  final region = [
    for (final m in RegExp(r'\(([^)]*)\)').allMatches(t))
      for (final r in m[1]!.split(RegExp(r',\s*')))
        if (regiones[r.trim().toLowerCase()] case final x?) enIngles ? r.trim() : x,
  ].join(', ');
  // La consola puede ir en el nombre de la carpeta («Juegos de PS2», «Mario Kart (Wii)»).
  if (plataforma.isEmpty) plataforma = plataformaDeTexto(t)?.nombre ?? '';
  t = t
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
      .replaceAll(RegExp(r'[_]+'), ' ')
      .replaceAll(RegExp(r'\b(v\d+(\.\d+)*|rev ?\d+|disc ?\d+|disco ?\d+|cd ?\d+)\b', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // «Legend of Zelda, The» → «The Legend of Zelda».
  final m = RegExp(r'^(.*?), (The|A|An|El|La|Los|Las)(\s+-\s+.*)?$', caseSensitive: false).firstMatch(t);
  if (m != null) t = '${m[2]} ${m[1]}${m[3] ?? ''}';
  return (titulo: t, plataforma: plataforma, region: region);
}

/// Mención de las bases (sus condiciones piden decir de dónde salen los datos).
String get creditoJuegos => tr(
  'Datos de ScreenScraper (screenscraper.fr), IGDB (igdb.com), TheGamesDB (thegamesdb.net), RAWG (rawg.io) y la '
  'Biblioteca Nacional de España.',
);
