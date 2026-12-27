// TotalTeca 2026 – datos de los CD de audio desde MusicBrainz (título, artista, año, género,
// pistas y código de barras). Con el CD en el lector se consulta por el identificador del disco;
// sin él («Buscar disco en MusicBrainz»), por artista y álbum o por código de barras. La carátula no
// se guarda en el catálogo: se muestra desde Cover Art Archive cuando hay conexión.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueNotifier;

import '../nucleo/catalogo.dart';
import 'formato.dart';
import '../idioma/idioma.dart';
import 'red.dart';

class PistaMB {
  const PistaMB({required this.numero, required this.titulo, required this.artista, required this.ms});
  final int numero;
  final String titulo, artista;
  final int ms;
}

class DiscoMB {
  const DiscoMB({
    required this.idEdicion,
    required this.titulo,
    required this.artista,
    required this.anio,
    required this.genero,
    required this.codigoBarras,
    required this.pais,
    required this.disco,
    required this.discos,
    required this.pistas,
  });
  final String idEdicion, titulo, artista, anio, genero, codigoBarras, pais;

  /// Disco dentro de la edición (1 de 2…) y cuántos tiene.
  final int disco, discos;
  final List<PistaMB> pistas;

  /// «Artista - Álbum», para mostrarlo.
  String get nombre => artista.isEmpty ? titulo : '$artista - $titulo';

  /// Nombre de la unidad: «Artista - Álbum - Año» con la primera letra de cada palabra en mayúscula
  /// (pedido por el usuario); sin « (CD 2)» aunque la edición tenga varios discos (ver nombreDiscoMB).
  String get nombreUnidad => nombreUnidadMB(artista, titulo, anio);

  /// Texto para elegir entre varias ediciones del mismo disco.
  String get descripcion => [
    nombre,
    if (anio.isNotEmpty) anio,
    if (pais.isNotEmpty) pais,
    if (discos > 1) tr('disco {disco} de {discos}', {'disco': disco, 'discos': discos}),
    if (codigoBarras.isNotEmpty) tr('código {codigoBarras}', {'codigoBarras': codigoBarras}),
  ].join(' · ');

  static String caratula(String idEdicion) => 'https://coverartarchive.org/release/$idEdicion/front-250';
}

/// «Artista - Álbum - Año» (sin lo que falte), con la primera letra de cada palabra en mayúscula: así se
/// llaman siempre las unidades que vienen de MusicBrainz (pedido por el usuario el 14/12/2026).
String nombreUnidadMB(String artista, String titulo, String anio) =>
    mayusculaCadaPalabra([artista, titulo, anio].map((x) => x.trim()).where((x) => x.isNotEmpty).join(' - '));

String _artistas(Object? creditos) {
  if (creditos is! List) return '';
  final b = StringBuffer();
  for (final c in creditos) {
    if (c is! Map) continue;
    b
      ..write(c['name'] ?? (c['artist'] is Map ? c['artist']['name'] : '') ?? '')
      ..write(c['joinphrase'] ?? '');
  }
  return b.toString().trim();
}

String _genero(Map r) {
  for (final fuente in [r['genres'], (r['release-group'] as Map?)?['genres']]) {
    if (fuente is List && fuente.isNotEmpty) {
      final g = [...fuente.whereType<Map>()]..sort((a, b) => ((b['count'] ?? 0) as num).compareTo(a['count'] ?? 0));
      final n = '${g.first['name'] ?? ''}';
      if (n.isNotEmpty) return n[0].toUpperCase() + n.substring(1);
    }
  }
  return '';
}

/// El disco [medio] (uno de los «media» de la edición [r]) con sus pistas.
DiscoMB _discoDesdeMedio(Map r, Map medio, int discos) {
  final artista = _artistas(r['artist-credit']);
  final fecha = '${r['date'] ?? (r['release-group'] as Map?)?['first-release-date'] ?? ''}';
  return DiscoMB(
    idEdicion: '${r['id'] ?? ''}',
    titulo: '${r['title'] ?? ''}',
    artista: artista,
    anio: fecha.length >= 4 ? fecha.substring(0, 4) : '',
    genero: _genero(r),
    codigoBarras: '${r['barcode'] ?? ''}',
    pais: '${r['country'] ?? ''}',
    disco: (medio['position'] as num?)?.toInt() ?? 1,
    discos: discos,
    pistas: [
      for (final t in (medio['tracks'] as List? ?? const []).whereType<Map>())
        PistaMB(
          numero: (t['position'] as num?)?.toInt() ?? int.tryParse('${t['number']}') ?? 0,
          titulo: '${t['title'] ?? (t['recording'] as Map?)?['title'] ?? ''}',
          artista: _artistas(t['artist-credit']).isEmpty ? artista : _artistas(t['artist-credit']),
          ms: (t['length'] as num?)?.toInt() ?? ((t['recording'] as Map?)?['length'] as num?)?.toInt() ?? 0,
        ),
    ],
  );
}

/// Ediciones de la respuesta de MusicBrainz a `/ws/2/discid/<id>` que contienen el disco [idDisco].
List<DiscoMB> discosDesdeJson(Map<String, dynamic> j, String idDisco) {
  final out = <DiscoMB>[];
  for (final r in (j['releases'] as List? ?? const []).whereType<Map>()) {
    final medios = (r['media'] as List? ?? const []).whereType<Map>().toList();
    var medio = medios.cast<Map?>().firstWhere(
      (m) => (m!['discs'] as List? ?? const []).any((d) => d is Map && d['id'] == idDisco),
      orElse: () => null,
    );
    medio ??= medios.length == 1 ? medios.first : null;
    if (medio == null) continue;
    out.add(_discoDesdeMedio(r, medio, medios.length));
  }
  return out;
}

/// Resultado de una consulta: las ediciones encontradas, o el motivo de no tener ninguna.
class ConsultaMB {
  const ConsultaMB(this.discos, [this.problema = '']);
  final List<DiscoMB> discos;
  final String problema;
}

// --- peticiones a MusicBrainz ----------------------------------------------------------------

/// Respuesta de MusicBrainz: código HTTP y cuerpo.
typedef RespuestaMB = ({int codigo, String cuerpo});

/// Hace la petición a MusicBrainz. Las pruebas lo sustituyen por respuestas escritas a mano (en el
/// entorno de desarrollo musicbrainz.org no se puede alcanzar).
Future<RespuestaMB> Function(Uri uri) peticionMB = _peticionRed;

/// Tiempo mínimo entre dos peticiones: MusicBrainz admite una por segundo como mucho.
Duration pausaMB = const Duration(milliseconds: 1100);

// Como piden las normas de MusicBrainz: programa/versión ( contacto ). La dirección pública del proyecto.
const _agenteMB = 'TotalTeca/1.1.0 ( https://github.com/K4rnyx-lab/TotalTeca )';

/// Sin conexión, el servidor no se encuentra o tarda demasiado.
String get sinConexionMB => tr(
  'No se puede conectar con MusicBrainz. Comprueba la conexión a Internet y vuelve a intentarlo dentro de un rato.',
);

Future<RespuestaMB> _peticionRed(Uri uri) async {
  // 15 s para conectar: con redes lentas (o MusicBrainz lento) 8 s se quedaban cortos.
  final cliente = await clienteHttp(espera: const Duration(seconds: 15));
  try {
    final pet = await cliente.getUrl(uri);
    pet.headers
      ..set(HttpHeaders.userAgentHeader, _agenteMB)
      ..set(HttpHeaders.acceptHeader, 'application/json');
    final resp = await pet.close().timeout(const Duration(seconds: 30));
    final cuerpo = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 30));
    return (codigo: resp.statusCode, cuerpo: cuerpo);
  } finally {
    cliente.close(force: true);
  }
}

// Cada petición reserva su turno al pedirse: empieza [pausaMB] después de la anterior como pronto (también
// si se piden varias a la vez).
DateTime _siguienteTurno = DateTime(2000);

Future<RespuestaMB> _pedirUnaVez(Uri uri) async {
  final ahora = DateTime.now();
  final turno = _siguienteTurno.isAfter(ahora) ? _siguienteTurno : ahora;
  _siguienteTurno = turno.add(pausaMB);
  final espera = turno.difference(ahora);
  if (espera > Duration.zero) await Future<void>.delayed(espera);
  return peticionMB(uri);
}

/// Esperas antes de cada reintento cuando MusicBrainz está muy ocupado (503) o pide ir más despacio
/// (429), cosa que pasa a menudo (avisado por el usuario): se vuelve a pedir solo, sin molestar. Unos 30 s en
/// total antes de rendirse (aceptado por el usuario el 18/12/2026); si contesta antes, se sigue en el acto.
List<Duration> esperasReintentoMB = const [
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 8),
  Duration(seconds: 16),
];

/// Qué pasa mientras se espera a MusicBrainz («ocupado; reintento en 4 s…»); '' = nada especial. Las
/// ventanas lo enseñan bajo su barra de progreso, para que no parezca que el programa se ha quedado colgado.
final esperaMB = ValueNotifier<String>('');

/// Fallos de red pasajeros (sin cobertura un momento, el servidor no contesta a tiempo): se reintenta dos veces.
List<Duration> esperasFalloRedMB = const [Duration(seconds: 2), Duration(seconds: 5)];

/// El motivo de un fallo de conexión, en pocas palabras (para el mensaje: ayuda a saber qué pasa).
String motivoFalloRed(Object e) => switch (e) {
  TimeoutException() => tr('tarda demasiado en contestar'),
  HandshakeException() => tr('fallo de la conexión segura (certificado)'),
  SocketException(:final osError) when osError != null => tr('sin conexión ({x})', {'x': osError.message}),
  SocketException() => tr('sin conexión'),
  HttpException(:final message) => message,
  _ => '${e.runtimeType}',
};

bool _esFalloRed(Object e) =>
    e is SocketException || e is TimeoutException || e is HttpException || e is HandshakeException;

/// El mensaje de un fallo: sin conexión (con su motivo) o una respuesta que el programa no ha sabido leer (antes
/// las dos decían «No se puede conectar», y así no se sabía qué pasaba; avisado por el usuario el 24/12/2026).
String _sinConexionCon(Object e) => _esFalloRed(e)
    ? tr('{x} Motivo: {m}.', {'x': sinConexionMB, 'm': motivoFalloRed(e)})
    : tr('MusicBrainz ha contestado, pero TotalTeca no ha sabido leer la respuesta ({x}). Vuelve a intentarlo.', {
        'x': '$e'.split('\n').first,
      });

/// Reintentos que quedan mientras MusicBrainz siga ocupado, comunes a todas las peticiones seguidas: una búsqueda
/// en cadena (código, catálogo, Depósito Legal, artista y álbum) volvía a empezar «reintento 1 de 4» en cada paso y
/// tardaba minutos (portable n276). Vuelven a estar todos en cuanto MusicBrainz contesta bien o tras 90 s sin pedir.
int? _reintentosQuedan;
DateTime _ultimaPeticionMB = DateTime.fromMillisecondsSinceEpoch(0);

/// Para las pruebas: todos los reintentos otra vez.
void reiniciarReintentosMB() => _reintentosQuedan = null;

Future<RespuestaMB> _pedir(Uri uri) async {
  final ahora = DateTime.now();
  if (_reintentosQuedan == null || ahora.difference(_ultimaPeticionMB) > const Duration(seconds: 90)) {
    _reintentosQuedan = esperasReintentoMB.length;
  }
  _ultimaPeticionMB = ahora;
  try {
    final r = await _pedirConReintentos(uri);
    if (r.codigo != 503 && r.codigo != 429) _reintentosQuedan = esperasReintentoMB.length;
    return r;
  } finally {
    _ultimaPeticionMB = DateTime.now();
  }
}

Future<RespuestaMB> _pedirConReintentos(Uri uri) async {
  // Cuando MusicBrainz está saturado (pasa a menudo; el 24/12/2026 la mitad de las peticiones daban 503 y la
  // otra mitad cortaban la conexión a los 15-20 s), unas veces contesta «ocupado» y otras no contesta: las dos
  // cosas se reintentan con la misma cuenta atrás. Si al final no ha contestado pero antes dijo «ocupado», se
  // da por ocupado (antes salía «No se puede conectar», y no era la conexión del usuario).
  final n = esperasReintentoMB.length;
  var vistoOcupado = false;
  var fallosRed = 0;
  try {
    for (var i = n - (_reintentosQuedan ?? n).clamp(0, n); ; i++) {
      RespuestaMB? r;
      Object? fallo;
      try {
        r = await _pedirUnaVez(uri);
      } on Object catch (e) {
        if (!_esFalloRed(e)) rethrow;
        fallo = e;
        fallosRed++;
      }
      if (r != null && r.codigo != 503 && r.codigo != 429) return r;
      if (r != null) vistoOcupado = true;
      final ultimo = i >= n || (fallo != null && !vistoOcupado && fallosRed > esperasFalloRedMB.length);
      if (ultimo) {
        if (r != null) return r;
        if (vistoOcupado) return (codigo: 503, cuerpo: '');
        throw fallo!;
      }
      final espera = fallo != null && !vistoOcupado ? esperasFalloRedMB[fallosRed - 1] : esperasReintentoMB[i];
      if (fallo == null || vistoOcupado) _reintentosQuedan = n - i - 1;
      // Cuenta atrás de segundo en segundo.
      var queda = espera;
      while (queda > Duration.zero) {
        final s = (queda.inMilliseconds / 1000).ceil();
        esperaMB.value = fallo != null && !vistoOcupado
            ? tr('No contesta MusicBrainz; reintento {x} de {n}…', {'x': fallosRed, 'n': esperasFalloRedMB.length})
            : tr('MusicBrainz está muy ocupado; reintento {x} de {n} en {s} s…', {'x': i + 1, 'n': n, 's': s});
        final paso = queda < const Duration(seconds: 1) ? queda : const Duration(seconds: 1);
        await Future<void>.delayed(paso);
        queda -= paso;
      }
      if (vistoOcupado || fallo == null) {
        esperaMB.value = tr('MusicBrainz estaba muy ocupado; reintento {x} de {n}…', {'x': i + 1, 'n': n});
      }
    }
  } finally {
    esperaMB.value = '';
  }
}

/// Motivo legible de una respuesta que no es 200.
String _problemaCodigo(int codigo) => codigo == 503 || codigo == 429
    ? tr(
        'MusicBrainz está muy ocupado ahora mismo: TotalTeca lo ha intentado varias veces sin suerte. '
        'Espera un minuto y vuelve a intentarlo (no es un fallo de TotalTeca ni de tu conexión).',
      )
    : tr('MusicBrainz no respondió bien (código {codigo}). Vuelve a intentarlo dentro de un rato.', {'codigo': codigo});

/// Busca el disco en MusicBrainz. Nunca lanza: sin conexión o sin datos devuelve el motivo.
Future<ConsultaMB> buscarEnMusicBrainz(String idDisco) async {
  if (idDisco.isEmpty) return ConsultaMB([], tr('No se pudo leer la tabla de contenidos del disco.'));
  try {
    final uri = Uri.https('musicbrainz.org', '/ws/2/discid/$idDisco', {
      'inc': 'recordings artist-credits release-groups genres',
      'fmt': 'json',
    });
    final r = await _pedir(uri);
    if (r.codigo == 404) return ConsultaMB([], tr('Este disco no está en MusicBrainz.'));
    if (r.codigo != 200) return ConsultaMB([], _problemaCodigo(r.codigo));
    final discos = discosDesdeJson(jsonDecode(r.cuerpo) as Map<String, dynamic>, idDisco);
    return ConsultaMB(discos, discos.isEmpty ? tr('Este disco no está en MusicBrainz.') : '');
  } catch (_) {
    return ConsultaMB([], tr('Sin conexión con MusicBrainz.'));
  }
}

// --- buscar un disco sin tenerlo en el lector --------------------------------------------------

/// Una edición encontrada al buscar por artista y álbum o por código de barras (lo que trae la búsqueda,
/// sin las pistas: esas se piden al elegirla, con [pedirEdicion]).
class EdicionMB {
  const EdicionMB({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.fecha,
    required this.pais,
    required this.formato,
    required this.pistas,
    required this.discos,
    required this.codigoBarras,
    this.aclaracion = '',
    this.sello = '',
  });

  final String id, titulo, artista, fecha, pais, codigoBarras;

  /// Formato de los discos: «CD», «2×CD», «CD + DVD-Video»… ('' si MusicBrainz no lo sabe).
  final String formato;

  /// Pistas en total y número de discos de la edición.
  final int pistas, discos;

  /// Aclaración de MusicBrainz para distinguir ediciones («remasterizado», «edición de lujo»…).
  final String aclaracion;

  /// Sello discográfico (el primero).
  final String sello;

  String get anio => fecha.length >= 4 ? fecha.substring(0, 4) : '';

  /// «Artista - Álbum», para mostrarlo.
  String get nombre => artista.isEmpty ? titulo : '$artista - $titulo';

  /// Nombre de la unidad: «Artista - Álbum - Año», como el de [DiscoMB.nombreUnidad].
  String get nombreUnidad => nombreUnidadMB(artista, titulo, anio);

  /// Dirección de la carátula pequeña en Cover Art Archive.
  String get caratula => DiscoMB.caratula(id);

  factory EdicionMB.desdeJson(Map r) {
    final medios = (r['media'] as List? ?? const []).whereType<Map>().toList();
    final sellos = (r['label-info'] as List? ?? const []).whereType<Map>();
    return EdicionMB(
      id: '${r['id'] ?? ''}',
      titulo: '${r['title'] ?? ''}',
      artista: _artistas(r['artist-credit']),
      fecha: '${r['date'] ?? ''}',
      pais: '${r['country'] ?? ''}',
      formato: formatoMedios(medios),
      pistas:
          (r['track-count'] as num?)?.toInt() ??
          medios.fold<int>(0, (t, m) => t + ((m['track-count'] as num?)?.toInt() ?? 0)),
      discos: medios.length,
      codigoBarras: '${r['barcode'] ?? ''}',
      aclaracion: '${r['disambiguation'] ?? ''}',
      sello: sellos
          .map((l) => '${(l['label'] as Map?)?['name'] ?? ''}')
          .firstWhere((x) => x.isNotEmpty, orElse: () => ''),
    );
  }
}

/// «CD», «2×CD», «CD + DVD-Video»… a partir de los «media» de una edición.
String formatoMedios(List<Map> medios) {
  final partes = <(String, int)>[];
  for (final m in medios) {
    final f = '${m['format'] ?? ''}'.trim();
    final nombre = f.isEmpty ? (enIngles ? 'Disc' : 'Disco') : f;
    if (partes.isNotEmpty && partes.last.$1 == nombre) {
      partes.last = (nombre, partes.last.$2 + 1);
    } else {
      partes.add((nombre, 1));
    }
  }
  if (partes.length == 1 && partes.first.$1 == 'Disco' && medios.every((m) => '${m['format'] ?? ''}'.isEmpty)) {
    return '';
  }
  return partes.map((x) => x.$2 > 1 ? '${x.$2}×${x.$1}' : x.$1).join(' + ');
}

/// Resultado de una búsqueda: las ediciones (como mucho [limiteBusquedaMB]), cuántas hay en total y,
/// si no hay ninguna, el motivo.
class BusquedaMB {
  const BusquedaMB(this.ediciones, {this.total = 0, this.problema = ''});
  final List<EdicionMB> ediciones;
  final int total;
  final String problema;
}

/// Ediciones que se piden en cada búsqueda.
const limiteBusquedaMB = 50;

/// Ediciones de la respuesta de `/ws/2/release?query=…`.
List<EdicionMB> edicionesDesdeJson(Map<String, dynamic> j) => [
  for (final r in (j['releases'] as List? ?? const []).whereType<Map>()) EdicionMB.desdeJson(r),
];

/// Una frase para la consulta de MusicBrainz (Lucene), entre comillas.
String _frase(String t) => '"${t.trim().replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

/// Consulta por artista y álbum (cualquiera de los dos puede ir vacío, no los dos).
String consultaArtistaAlbum(String artista, String album) {
  artista = sinAnio(artista);
  album = sinAnio(album);
  return [
    if (artista.trim().isNotEmpty) 'artist:${_frase(artista)}',
    if (album.trim().isNotEmpty) 'release:${_frase(album)}',
  ].join(' AND ');
}

/// Quita un año pegado al principio o al final («(1975) - Queen», «[1975] Queen», «1975 - Queen»,
/// «Queen - 1975», «Queen (1975)»): MusicBrainz no lo encuentra si va dentro del artista o del álbum.
String sinAnio(String t) {
  // Con paréntesis o corchetes, o separado con un guion: «The 1975» o «1999» se quedan como están.
  final r = t
      .replaceFirst(RegExp(r'^\s*(?:[\(\[](?:19|20)\d\d[\)\]]\s*[-–—.:]?|(?:19|20)\d\d\s*[-–—.:])\s*'), '')
      .replaceFirst(RegExp(r'\s*(?:[-–—]\s*(?:19|20)\d\d|[\(\[](?:19|20)\d\d[\)\]])\s*$'), '')
      .trim();
  return r.isEmpty ? t.trim() : r;
}

/// El año pegado al principio o al final que quita [sinAnio] («(1975) - Queen» → «1975»); '' si no lleva.
String anioEscrito(String t) {
  final s = sinAnio(t);
  if (s == t.trim()) return '';
  final i = t.indexOf(s);
  final fuera = i < 0 ? t : t.replaceRange(i, i + s.length, ' ');
  return RegExp(r'(?:19|20)\d\d').firstMatch(fuera)?.group(0) ?? '';
}

/// El código de barras solo con sus cifras (sin espacios ni guiones), o '' si no tiene ninguna.
String limpiarCodigoBarras(String codigo) => codigo.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');

/// Consulta por código de barras. Un UPC-A (12 cifras) es el mismo código que el EAN-13 con un 0 delante, y
/// MusicBrainz lo tiene apuntado de una forma u otra según quién metió el disco: se buscan las dos.
String consultaCodigoBarras(String codigo) {
  final c = limpiarCodigoBarras(codigo);
  if (RegExp(r'^\d{12}$').hasMatch(c)) return 'barcode:($c OR 0$c)';
  if (RegExp(r'^0\d{12}$').hasMatch(c)) return 'barcode:($c OR ${c.substring(1)})';
  return 'barcode:$c';
}

/// Lo que dice una búsqueda que no encuentra nada (para saber si probar otra).
String get sinResultadosMB => tr('MusicBrainz no tiene ningún disco que coincida con la búsqueda.');

/// Busca ediciones en MusicBrainz con la consulta [consulta] (ver [consultaArtistaAlbum] y
/// [consultaCodigoBarras]). Nunca lanza: si algo falla, el motivo va en [BusquedaMB.problema].
Future<BusquedaMB> buscarEdiciones(String consulta) async {
  if (consulta.trim().isEmpty) return BusquedaMB([], problema: tr('Escribe qué quieres buscar.'));
  try {
    final uri = Uri.https('musicbrainz.org', '/ws/2/release', {
      'query': consulta,
      'limit': '$limiteBusquedaMB',
      'fmt': 'json',
    });
    final r = await _pedir(uri);
    if (r.codigo != 200) return BusquedaMB([], problema: _problemaCodigo(r.codigo));
    final j = jsonDecode(r.cuerpo) as Map<String, dynamic>;
    final ediciones = edicionesDesdeJson(j);
    return BusquedaMB(
      ediciones,
      total: (j['count'] as num?)?.toInt() ?? ediciones.length,
      problema: ediciones.isEmpty ? sinResultadosMB : '',
    );
  } on FormatException {
    return BusquedaMB([], problema: tr('MusicBrainz respondió algo que no se entiende. Vuelve a intentarlo.'));
  } catch (e) {
    return BusquedaMB([], problema: _sinConexionCon(e));
  }
}

/// Todos los discos de la edición [r] (la respuesta de `/ws/2/release/<id>`), uno por cada «medium»,
/// con sus pistas.
List<DiscoMB> discosDeEdicion(Map<String, dynamic> r) {
  final medios = (r['media'] as List? ?? const []).whereType<Map>().toList();
  return [for (final m in medios) _discoDesdeMedio(r, m, medios.length)];
}

/// Formato de cada disco de la edición [r] («CD», «DVD-Video»…), en el orden de [discosDeEdicion].
List<String> formatosDeEdicion(Map<String, dynamic> r) => [
  for (final m in (r['media'] as List? ?? const []).whereType<Map>()) '${m['format'] ?? ''}',
];

/// Una edición con sus discos y pistas, o el motivo de no tenerla.
class EdicionCompletaMB {
  const EdicionCompletaMB(this.discos, {this.formatos = const [], this.titulos = const [], this.problema = ''});
  final List<DiscoMB> discos;

  /// Formato y título propio de cada disco («CD», «Bonus»…; '' si no tiene).
  final List<String> formatos, titulos;
  final String problema;
}

/// Pide a MusicBrainz la edición [id] con sus pistas, artistas y géneros. Nunca lanza.
Future<EdicionCompletaMB> pedirEdicion(String id) async {
  try {
    final uri = Uri.https('musicbrainz.org', '/ws/2/release/$id', {
      'inc': 'recordings artist-credits release-groups genres labels',
      'fmt': 'json',
    });
    final r = await _pedir(uri);
    if (r.codigo == 404) return EdicionCompletaMB([], problema: tr('Esta edición ya no está en MusicBrainz.'));
    if (r.codigo != 200) return EdicionCompletaMB([], problema: _problemaCodigo(r.codigo));
    final j = jsonDecode(r.cuerpo) as Map<String, dynamic>;
    final discos = discosDeEdicion(j);
    return EdicionCompletaMB(
      discos,
      formatos: formatosDeEdicion(j),
      titulos: [for (final m in (j['media'] as List? ?? const []).whereType<Map>()) '${m['title'] ?? ''}'],
      problema: discos.isEmpty ? tr('MusicBrainz no tiene la lista de pistas de esta edición.') : '',
    );
  } on FormatException {
    return EdicionCompletaMB([], problema: tr('MusicBrainz respondió algo que no se entiende. Vuelve a intentarlo.'));
  } catch (e) {
    return EdicionCompletaMB([], problema: _sinConexionCon(e));
  }
}

/// Pone los datos del disco en las pistas de la unidad («Pista 01»…, también dentro de la
/// carpeta «Pistas de audio» de los CD mixtos) y el código de barras si la unidad no tiene.
/// Devuelve cuántas pistas se han completado.
int aplicarDiscoMB(Catalogo c, int unidad, DiscoMB d, {String codigoBarrasActual = ''}) {
  final porNumero = {for (final p in d.pistas) p.numero: p};
  var n = 0;
  void recorrer(int? carpeta) {
    for (final e in c.contenido(unidad, carpeta)) {
      if (e.esCarpeta) {
        if (e.nombre == 'Pistas de audio') recorrer(e.id);
        continue;
      }
      // «Pista 01» (o ya con título, «01 - Título», si se vuelve a buscar).
      final m = RegExp(r'^(?:Pista (\d+)|(\d+) - .*)$').firstMatch(e.nombre);
      final p = m == null ? null : porNumero[int.parse(m.group(1) ?? m.group(2)!)];
      if (p == null) continue;
      final media = e.multimedia.con({
        'ti': p.titulo,
        'ar': p.artista,
        'al': d.titulo,
        'y': d.anio,
        'g': d.genero,
        'mb': d.idEdicion,
      });
      c.ponerMultimedia(e.id, media.aTexto());
      // El nombre de la pista pasa a ser su título: «01 - Mi canción» (decidido por el usuario).
      final titulo = p.titulo.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      if (titulo.isNotEmpty) c.renombrar('entrada', e.id, '${p.numero.toString().padLeft(2, '0')} - $titulo');
      n++;
    }
  }

  recorrer(null);
  if (codigoBarrasActual.isEmpty && d.codigoBarras.isNotEmpty) c.ponerCodigoBarras(unidad, d.codigoBarras);
  return n;
}
