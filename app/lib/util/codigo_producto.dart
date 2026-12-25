// TotalTeca 2026 – Qué es un código de barras de producto (ni ISBN ni ISSN): su título y su tipo, buscados en cadena
// en la Biblioteca Nacional de España, UPCitemdb (gratis, sin clave, 100 consultas al día por conexión) y Discogs
// (gratis, con una clave personal). TMDb solo busca por título: con esto un DVD con solo su código de barras da su
// título (A55 con la APK 19, 24/12/2026; decidido por el usuario el mismo día). En cuanto una base lo tiene, se para.
import 'dart:convert';
import 'dart:io';

import 'foto_disco.dart' show MedioFoto, medioDeTipoBne;
import 'libros.dart' show fichaPorCodigoBarras;
import '../idioma/idioma.dart' show tr;
import 'red.dart';
import 'tmdb.dart' show consultaDeNombre;

/// Clave de Discogs que lleva el programa (secreto DISCOGS_TOKEN de GitHub); si falta, la de los ajustes.
const discogsTokenCompilado = String.fromEnvironment('DISCOGS_TOKEN');

/// La clave de Discogs que se usa (la pone EstadoApp: la de los ajustes o la del programa).
String Function() claveDiscogsActual = () => discogsTokenCompilado;

/// Lo encontrado: título (limpio, para buscar), artista (discos), año, tipo y de qué base sale.
class ProductoCodigo {
  const ProductoCodigo({required this.titulo, this.artista = '', this.anio = '', this.medio, required this.base});
  final String titulo, artista, anio, base;
  final MedioFoto? medio;
}

typedef RespuestaProducto = ({int codigo, String cuerpo});

/// Hace la petición (con cabeceras). Las pruebas lo sustituyen.
Future<RespuestaProducto> Function(Uri uri, Map<String, String> cabeceras) peticionProducto = _peticionRed;

Future<RespuestaProducto> _peticionRed(Uri uri, Map<String, String> cabeceras) async {
  final cliente = await clienteHttp();
  try {
    final pet = await cliente.getUrl(uri);
    pet.headers
      ..set(HttpHeaders.userAgentHeader, 'TotalTeca/1.1.0 +https://github.com/K4rnyx-lab/TotalTeca')
      ..set(HttpHeaders.acceptHeader, 'application/json');
    cabeceras.forEach(pet.headers.set);
    final resp = await pet.close().timeout(const Duration(seconds: 15));
    final cuerpo = await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 20));
    return (codigo: resp.statusCode, cuerpo: cuerpo);
  } finally {
    cliente.close(force: true);
  }
}

/// Cache de la sesión (null = ninguna base lo tiene).
final Map<String, ProductoCodigo?> _cache = {};

/// Busca el código en cadena: BNE → UPCitemdb → Discogs (solo con [tokenDiscogs]). null si ninguna lo tiene (o no
/// contestan).
Future<ProductoCodigo?> buscarProductoPorCodigo(String codigo, {String? tokenDiscogs}) async {
  tokenDiscogs ??= claveDiscogsActual();
  final c = codigo.replaceAll(RegExp(r'\D'), '');
  if (c.length < 12 || c.length > 13) return null;
  if (_cache.containsKey(c)) return _cache[c];
  ProductoCodigo? r;
  try {
    final f = await fichaPorCodigoBarras(c);
    if (f != null && f.titulo.isNotEmpty) {
      r = ProductoCodigo(
        titulo: f.titulo,
        artista: f.artista,
        anio: f.anio,
        medio: medioDeTipoBne(f.tipo),
        base: 'Biblioteca Nacional de España',
      );
    }
  } catch (_) {}
  var fallo = false;
  void falla() => fallo = true;
  r ??= await _upcitemdb(c, falla);
  if (r == null && tokenDiscogs.trim().isNotEmpty) r = await _discogs(c, tokenDiscogs.trim(), falla);
  if (r == null && fallo) {
    _sinComprobar.add(c);
  } else {
    _sinComprobar.remove(c);
    _cache[c] = r;
  }
  return r;
}

/// Códigos que no se han podido comprobar del todo (una base no contestó o se pasó su límite diario): no se guardan
/// como «no está» y se vuelven a mirar la próxima vez.
final Set<String> _sinComprobar = {};

/// «El código … no está en la Biblioteca Nacional, UPCitemdb ni Discogs»: dice en qué bases se ha mirado (con la
/// clave de Discogs, también Discogs), para que se vea que se ha consultado (A55 con la APK 21).
String avisoProductoNoEsta(String codigo) => claveDiscogsActual().trim().isNotEmpty
    ? tr(
        'El código {x} no está en la Biblioteca Nacional, UPCitemdb ni Discogs. Haz una foto de la portada o escribe '
        'el título.',
        {'x': codigo},
      )
    : tr(
        'El código {x} no está en la Biblioteca Nacional ni en UPCitemdb. Haz una foto de la portada o escribe el '
        'título (con una clave de Discogs, en el menú de opciones, también se mira allí).',
        {'x': codigo},
      );

/// true si Discogs rechazó la clave en la última búsqueda (401: token mal copiado o anulado).
bool discogsRechazaClave = false;

/// true si la última búsqueda de [codigo] no pudo preguntar a todas las bases.
bool productoSinComprobar(String codigo) => _sinComprobar.contains(codigo.replaceAll(RegExp(r'\D'), ''));

/// Para las pruebas.
void olvidarProductos() {
  _cache.clear();
  _sinComprobar.clear();
}

/// Quita del nombre de un producto lo que no es el título: «(DVD)», «[Blu-ray]», «Widescreen», «Edición especial»…
String limpiarTituloProducto(String t) {
  var s = t
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
      .replaceAll(
        RegExp(
          r'\b(dvd|blu[\s-]?ray|bluray|4k|uhd|ultra hd|vhs|widescreen|full ?screen|pal|ntsc|region \d|zona \d|'
          r'special edition|collector.?s edition|edici[óo]n (especial|coleccionista)|import|importado|'
          r'audio cd|cd|vinyl|vinilo|lp)\b',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s*[-–:/,]+\s*$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.isEmpty) s = t.trim();
  return s;
}

MedioFoto? _medioDeCategoria(String categoria, String titulo) {
  final x = '$categoria $titulo'.toLowerCase();
  if (RegExp(r'video ?games?|videojuego|console|consola|playstation|nintendo|xbox').hasMatch(x)) return MedioFoto.juego;
  if (RegExp(r'dvd|blu|movie|film|video|pel[íi]cula').hasMatch(x)) return MedioFoto.pelicula;
  if (RegExp(r'music|cd|vinyl|album').hasMatch(x)) return MedioFoto.disco;
  if (RegExp(r'book|libro').hasMatch(x)) return MedioFoto.libro;
  return null;
}

Future<ProductoCodigo?> _upcitemdb(String c, void Function() falla) async {
  try {
    final r = await peticionProducto(Uri.https('api.upcitemdb.com', '/prod/trial/lookup', {'upc': c}), const {});
    // 404 = no lo tiene; 400 = código que no acepta; lo demás (429 límite, 5xx…) = no se ha podido mirar.
    if (r.codigo != 200) {
      if (r.codigo != 404 && r.codigo != 400) falla();
      return null;
    }
    final j = jsonDecode(r.cuerpo);
    final items = j is Map && j['items'] is List ? j['items'] as List : const [];
    for (final it in items.whereType<Map>()) {
      final titulo = '${it['title'] ?? ''}'.trim();
      if (titulo.isEmpty) continue;
      final limpio = limpiarTituloProducto(titulo);
      return ProductoCodigo(
        titulo: consultaDeNombre(limpio).titulo.isNotEmpty ? consultaDeNombre(limpio).titulo : limpio,
        anio: RegExp(r'\b(19|20)\d\d\b').firstMatch(titulo)?[0] ?? '',
        medio: _medioDeCategoria('${it['category'] ?? ''}', titulo),
        base: 'UPCitemdb',
      );
    }
  } catch (_) {
    falla();
  }
  return null;
}

Future<ProductoCodigo?> _discogs(String c, String token, void Function() falla) async {
  try {
    final r = await peticionProducto(
      Uri.https('api.discogs.com', '/database/search', {'barcode': c, 'per_page': '5'}),
      {'Authorization': 'Discogs token=$token'},
    );
    discogsRechazaClave = r.codigo == 401;
    if (r.codigo != 200) {
      falla();
      return null;
    }
    final j = jsonDecode(r.cuerpo);
    final res = j is Map && j['results'] is List ? j['results'] as List : const [];
    for (final it in res.whereType<Map>()) {
      final todo = '${it['title'] ?? ''}'.trim();
      if (todo.isEmpty) continue;
      // «Artista - Título».
      final guion = todo.indexOf(' - ');
      final artista = guion > 0 ? todo.substring(0, guion).trim() : '';
      final titulo = guion > 0 ? todo.substring(guion + 3).trim() : todo;
      final formatos = (it['format'] is List ? it['format'] as List : const []).join(' ');
      return ProductoCodigo(
        titulo: limpiarTituloProducto(titulo),
        artista: artista.replaceFirst(RegExp(r'\s*\(\d+\)$'), ''),
        anio: '${it['year'] ?? ''}',
        medio: RegExp(r'DVD|Blu-ray|VHS|Laserdisc', caseSensitive: false).hasMatch(formatos)
            ? MedioFoto.pelicula
            : MedioFoto.disco,
        base: 'Discogs',
      );
    }
  } catch (_) {
    falla();
  }
  return null;
}
