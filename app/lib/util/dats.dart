// TotalTeca 2026 – bajar y actualizar los DAT de No-Intro y Redump.
//
// Los DAT (listas de las ROM y discos buenos con sus huellas) se bajan de libretro-database, en GitHub, que los
// guarda al día en formato clrmamepro: metadat/no-intro y metadat/redump. Se listan con la API de GitHub (nombre,
// tamaño y huella git de cada uno) y se bajan de raw.githubusercontent.com. Cada colección va en su subcarpeta de la
// carpeta de los DAT («No-Intro», «Redump»), que el núcleo ya mira (tt_dat_find busca hasta 3 niveles).
//
// Para saber qué ha cambiado se guarda en la carpeta un índice («.totalteca-dats.json») con la huella git y el
// tamaño de lo bajado: si la huella de GitHub es otra, hay versión nueva; si el archivo ya no tiene ese tamaño
// (alguien lo cambió a mano), también se ofrece bajarlo. Los DAT puestos a mano con otros nombres no se tocan.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../idioma/idioma.dart';
import 'red.dart';

/// Una colección de DAT de libretro-database.
enum ColeccionDats {
  noIntro('No-Intro', 'metadat/no-intro'),
  redump('Redump', 'metadat/redump');

  const ColeccionDats(this.nombre, this.ruta);

  /// Nombre de la colección y de su subcarpeta.
  final String nombre;

  /// Carpeta en el repositorio.
  final String ruta;
}

const repositorioDats = 'libretro/libretro-database';

/// Un DAT que se puede bajar.
class DatRemoto {
  const DatRemoto({
    required this.coleccion,
    required this.archivo,
    required this.huella,
    required this.tamano,
    required this.url,
  });
  final ColeccionDats coleccion;

  /// Nombre del archivo («Nintendo - Game Boy.dat»).
  final String archivo;

  /// Huella git del archivo (cambia con cada versión).
  final String huella;
  final int tamano;
  final String url;

  /// La consola, como la escribe libretro («Nintendo - Game Boy»).
  String get consola => p.basenameWithoutExtension(archivo);

  /// Ruta relativa dentro de la carpeta de los DAT («No-Intro/Nintendo - Game Boy.dat»).
  String get relativa => '${coleccion.nombre}/$archivo';
}

/// Cómo está un DAT en la carpeta.
enum EstadoDat {
  /// No está.
  falta,

  /// Está y es la misma versión.
  alDia,

  /// Está, pero en GitHub hay otra versión (o se cambió a mano).
  nuevo,
}

typedef RespuestaDats = ({int codigo, List<int> cuerpo});

/// Pide una dirección y devuelve el código y los bytes. Se cambia en las pruebas.
Future<RespuestaDats> Function(Uri uri) peticionDats = _peticionRed;

Future<RespuestaDats> _peticionRed(Uri uri) async {
  final cliente = await clienteHttp(espera: const Duration(seconds: 15));
  try {
    final pet = await cliente.getUrl(uri);
    pet.headers.set(HttpHeaders.userAgentHeader, 'TotalTeca/2.0 (catalogador)');
    if (uri.host == 'api.github.com') pet.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final resp = await pet.close().timeout(const Duration(seconds: 40));
    final bytes = <int>[];
    await for (final trozo in resp.timeout(const Duration(seconds: 40))) {
      bytes.addAll(trozo);
    }
    return (codigo: resp.statusCode, cuerpo: bytes);
  } finally {
    cliente.close(force: true);
  }
}

String get tardaDats => tr('GitHub ha tardado demasiado en contestar. Vuelve a intentarlo.');

String get sinConexionDats =>
    tr('No se puede conectar con GitHub para bajar los DAT. Comprueba la conexión a Internet y vuelve a intentarlo.');

/// La lista de los DAT de No-Intro y Redump que hay en GitHub, ordenada por colección y consola.
Future<List<DatRemoto>> listaDatsRemotos() async {
  final todos = <DatRemoto>[];
  for (final c in ColeccionDats.values) {
    final RespuestaDats r;
    try {
      r = await peticionDats(Uri.https('api.github.com', '/repos/$repositorioDats/contents/${c.ruta}'));
    } on TimeoutException {
      throw tardaDats;
    } on SocketException {
      throw sinConexionDats;
    } on HandshakeException {
      throw sinConexionDats;
    } on HttpException {
      throw sinConexionDats;
    }
    if (r.codigo == 403 || r.codigo == 429) {
      throw tr(
        'GitHub no deja mirar la lista ahora (demasiadas consultas desde esta conexión). Vuelve a '
        'intentarlo dentro de una hora.',
      );
    }
    if (r.codigo != 200) throw tr('GitHub no respondió bien (código {codigo}).', {'codigo': r.codigo});
    final j = jsonDecode(utf8.decode(r.cuerpo));
    if (j is! List) throw tr('GitHub no respondió bien (código {codigo}).', {'codigo': r.codigo});
    for (final x in j) {
      if (x is! Map || x['type'] != 'file') continue;
      final nombre = '${x['name'] ?? ''}';
      if (!nombre.toLowerCase().endsWith('.dat')) continue;
      final url = x['download_url'];
      todos.add(
        DatRemoto(
          coleccion: c,
          archivo: nombre,
          huella: '${x['sha'] ?? ''}',
          tamano: (x['size'] as num?)?.toInt() ?? 0,
          url: url is String && url.isNotEmpty
              ? url
              : 'https://raw.githubusercontent.com/$repositorioDats/master/${c.ruta}/${Uri.encodeComponent(nombre)}',
        ),
      );
    }
  }
  return todos;
}

/// El índice de lo bajado: ruta relativa → (huella, tamaño).
class IndiceDats {
  IndiceDats._(this._archivo, this._datos);
  final File _archivo;
  final Map<String, ({String huella, int tamano})> _datos;

  static const nombreArchivo = '.totalteca-dats.json';

  static IndiceDats de(String carpeta) {
    final f = File(p.join(carpeta, nombreArchivo));
    final datos = <String, ({String huella, int tamano})>{};
    try {
      final j = jsonDecode(f.readAsStringSync());
      if (j is Map) {
        for (final e in j.entries) {
          final v = e.value;
          if (v is Map) datos['${e.key}'] = (huella: '${v['sha'] ?? ''}', tamano: (v['size'] as num?)?.toInt() ?? -1);
        }
      }
    } catch (_) {}
    return IndiceDats._(f, datos);
  }

  /// Cómo está [d] en la carpeta del índice.
  EstadoDat estado(DatRemoto d) {
    final f = File(p.join(_archivo.parent.path, d.coleccion.nombre, d.archivo));
    if (!f.existsSync()) return EstadoDat.falta;
    final v = _datos[d.relativa];
    if (v == null || v.huella != d.huella) return EstadoDat.nuevo;
    if (f.lengthSync() != v.tamano) return EstadoDat.nuevo;
    return EstadoDat.alDia;
  }

  void anotar(DatRemoto d, int tamano) {
    _datos[d.relativa] = (huella: d.huella, tamano: tamano);
    _archivo.parent.createSync(recursive: true);
    _archivo.writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert({
        for (final e in _datos.entries) e.key: {'sha': e.value.huella, 'size': e.value.tamano},
      }),
    );
  }
}

/// Baja [d] a su subcarpeta de [carpeta] (sustituye el que hubiera) y lo apunta en el índice.
///
/// Si GitHub tarda o se corta la conexión, lo intenta otra vez; si vuelve a fallar, el motivo va en castellano (antes
/// salía «TimeoutException after 0:00:20.000000…», APK 36 en el A55).
Future<void> bajarDat(String carpeta, DatRemoto d) async {
  late RespuestaDats r;
  for (var intento = 1; ; intento++) {
    try {
      r = await peticionDats(Uri.parse(d.url));
      break;
    } on Exception catch (e) {
      if (e is! TimeoutException && e is! SocketException && e is! HandshakeException && e is! HttpException) {
        rethrow;
      }
      if (intento < 2) continue;
      throw e is TimeoutException
          ? tr('«{dat}»: GitHub ha tardado demasiado en contestar. Vuelve a intentarlo.', {'dat': d.consola})
          : tr('«{dat}»: se ha cortado la conexión con GitHub. Vuelve a intentarlo.', {'dat': d.consola});
    }
  }
  if (r.codigo != 200 || r.cuerpo.isEmpty) {
    throw tr('No se ha podido bajar «{dat}» (código {codigo}).', {'dat': d.consola, 'codigo': r.codigo});
  }
  final dir = Directory(p.join(carpeta, d.coleccion.nombre))..createSync(recursive: true);
  // Primero a un archivo aparte y luego se cambia el nombre: si algo falla, el DAT de antes sigue entero.
  final destino = File(p.join(dir.path, d.archivo));
  final temporal = File('${destino.path}.bajando');
  await temporal.writeAsBytes(r.cuerpo, flush: true);
  if (destino.existsSync()) destino.deleteSync();
  temporal.renameSync(destino.path);
  IndiceDats.de(carpeta).anotar(d, r.cuerpo.length);
}

/// Texto que se deja en una carpeta de DAT vacía, para que se sepa para qué es.
String get textoLeemeDats => tr(
  'Carpeta de los DAT de TotalTeca 2026.\n\n'
  'Los DAT son listas de las ROM y discos de cada consola con sus huellas (No-Intro para cartuchos, Redump para '
  'discos). Con ellos TotalTeca reconoce tus ROM sin Internet.\n\n'
  'Para bajarlos o actualizarlos: en TotalTeca, menú de opciones › «Claves de las bases de juegos y DAT…» › '
  '«Bajar o actualizar los DAT». También puedes poner aquí DAT bajados a mano (.dat o .xml), en esta carpeta o en '
  'subcarpetas.\n',
);

/// Nombre del Léeme de la carpeta de los DAT.
String get nombreLeemeDats => tr('Léeme.txt');
