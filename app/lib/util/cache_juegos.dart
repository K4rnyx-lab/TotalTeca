// Caché en el aparato de lo que traen las bases de juegos (respuestas y carátulas), para no volver a pedir
// lo mismo: lo exige ScreenScraper a los programas con cuenta de desarrollador y ahorra el cupo de las demás
// (TheGamesDB da 1.000 peticiones al mes para todos los que usan la clave del programa).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Carpeta de la caché (la pone EstadoApp junto a los ajustes). null = sin caché (pruebas).
String? carpetaCacheJuegos;

/// Cuánto vale lo guardado: las fichas cambian poco; lo que no se encontró se vuelve a mirar antes.
const duracionCacheJuegos = Duration(days: 90);
const duracionCacheNoEsta = Duration(days: 7);
const duracionCacheImagenes = Duration(days: 365);

/// Parámetros que no forman parte de la pregunta (claves y cuentas): no van en la clave de la caché.
const _parametrosSecretos = {
  'devid',
  'devpassword',
  'ssid',
  'sspassword',
  'apikey',
  'key',
  'client_id',
  'client_secret',
};

/// Texto que identifica una petición sin las claves (para que cambiar de clave no vacíe la caché).
String claveCacheJuegos(Uri uri, {String? cuerpo}) {
  final q = Map.of(uri.queryParameters)..removeWhere((k, _) => _parametrosSecretos.contains(k));
  final orden = q.keys.toList()..sort();
  final consulta = orden.map((k) => '$k=${q[k]}').join('&');
  return '${uri.host}${uri.path}?$consulta${cuerpo == null ? '' : '#$cuerpo'}';
}

/// Nombre de archivo para una clave (dos FNV-1a de 32 bits; la clave entera va dentro y se comprueba).
String _nombre(String clave, String ext) {
  var a = 0x811c9dc5, b = 0x01000193 ^ clave.length;
  for (final c in utf8.encode(clave)) {
    a = ((a ^ c) * 0x01000193) & 0xffffffff;
    b = ((b ^ c) * 0x01000193 + 0x9e3779b9) & 0xffffffff;
  }
  return '${a.toRadixString(16).padLeft(8, '0')}${b.toRadixString(16).padLeft(8, '0')}.$ext';
}

Directory? _carpeta(String sub) {
  final c = carpetaCacheJuegos;
  return c == null ? null : Directory(p.join(c, sub));
}

/// Respuesta guardada de esa petición, si la hay y no ha caducado.
({int codigo, String cuerpo})? respuestaGuardada(String clave) {
  final dir = _carpeta('respuestas');
  if (dir == null) return null;
  try {
    final f = File(p.join(dir.path, _nombre(clave, 'json')));
    if (!f.existsSync()) return null;
    final j = jsonDecode(f.readAsStringSync()) as Map;
    if (j['clave'] != clave) return null;
    final codigo = j['codigo'] as int;
    final fecha = DateTime.fromMillisecondsSinceEpoch(j['fecha'] as int);
    final dura = codigo == 200 ? duracionCacheJuegos : duracionCacheNoEsta;
    if (DateTime.now().difference(fecha) > dura) return null;
    return (codigo: codigo, cuerpo: j['cuerpo'] as String);
  } catch (_) {
    return null;
  }
}

var _escritas = 0;

/// Guarda la respuesta (solo las buenas: 200, o 404 «no está»).
void guardarRespuesta(String clave, int codigo, String cuerpo) {
  if (codigo != 200 && codigo != 404) return;
  final dir = _carpeta('respuestas');
  if (dir == null) return;
  try {
    dir.createSync(recursive: true);
    File(p.join(dir.path, _nombre(clave, 'json'))).writeAsStringSync(
      jsonEncode({'clave': clave, 'codigo': codigo, 'fecha': DateTime.now().millisecondsSinceEpoch, 'cuerpo': cuerpo}),
    );
    if (++_escritas % 50 == 1) limpiarCacheJuegos();
  } catch (_) {}
}

/// Carátula guardada (bytes), si la hay.
Uint8List? imagenGuardada(String url) {
  final dir = _carpeta('imagenes');
  if (dir == null || url.isEmpty) return null;
  try {
    final f = File(p.join(dir.path, _nombre(url, 'img')));
    if (!f.existsSync()) return null;
    if (DateTime.now().difference(f.lastModifiedSync()) > duracionCacheImagenes) return null;
    return f.readAsBytesSync();
  } catch (_) {
    return null;
  }
}

void guardarImagen(String url, Uint8List datos) {
  final dir = _carpeta('imagenes');
  if (dir == null || url.isEmpty || datos.isEmpty) return;
  try {
    dir.createSync(recursive: true);
    File(p.join(dir.path, _nombre(url, 'img'))).writeAsBytesSync(datos);
  } catch (_) {}
}

/// Borra lo caducado.
void limpiarCacheJuegos() {
  for (final (sub, dura) in [('respuestas', duracionCacheJuegos), ('imagenes', duracionCacheImagenes)]) {
    final dir = _carpeta(sub);
    if (dir == null || !dir.existsSync()) continue;
    try {
      for (final f in dir.listSync().whereType<File>()) {
        if (DateTime.now().difference(f.lastModifiedSync()) > dura) f.deleteSync();
      }
    } catch (_) {}
  }
}
