// Lista de los juegos de arcade y Neo Geo por su nombre corto («thoop» = Thunder Hoop, «mslug» = Metal Slug),
// sacada de los DAT públicos de MAME (libretro-database) y FinalBurn Neo, que va dentro del programa
// (assets/juegos/arcade.tsv.gz). Así el .zip o .7z de un juego de arcade se reconoce sin conexión y sin claves,
// como hacen los programas que crean los gamelist.xml.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

/// Lo que se apunta como origen del título cuando sale de esta lista.
const baseNombresArcade = 'MAME / FinalBurn Neo';

/// Un juego de la lista: título completo (como lo da el DAT), año, fabricante y si es de Neo Geo.
typedef JuegoArcade = ({String titulo, String anio, String fabricante, bool neoGeo});

Map<String, JuegoArcade>? _lista;
Future<Map<String, JuegoArcade>>? _cargando;

/// Para las pruebas: pone la lista a mano (null = volver a leerla del programa).
void ponerNombresArcade(Map<String, JuegoArcade>? lista) {
  _lista = lista;
  _cargando = null;
  _porTitulo = null;
}

Map<String, JuegoArcade> leerNombresArcade(List<int> gz) {
  final out = <String, JuegoArcade>{};
  for (final l in const LineSplitter().convert(utf8.decode(GZipCodec().decode(gz)))) {
    if (l.isEmpty || l.startsWith('#')) continue;
    final c = l.split('\t');
    if (c.length < 2) continue;
    out[c[0]] = (
      titulo: c[1],
      anio: c.length > 2 ? c[2] : '',
      fabricante: c.length > 3 ? c[3] : '',
      neoGeo: c.length > 4 && c[4] == 'N',
    );
  }
  return out;
}

Future<Map<String, JuegoArcade>> _cargar() async {
  if (_lista != null) return _lista!;
  return _cargando ??= () async {
    try {
      final d = await rootBundle.load('assets/juegos/arcade.tsv.gz');
      _lista = leerNombresArcade(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
      _porTitulo = null;
    } catch (_) {
      _lista = {};
    }
    return _lista!;
  }();
}

/// El juego de arcade o Neo Geo con ese nombre corto (sin la extensión: «thoop»), o null si no está en la lista.
Future<JuegoArcade?> juegoArcade(String corto) async {
  final k = corto.trim().toLowerCase();
  if (k.isEmpty) return null;
  return (await _cargar())[k];
}

Map<String, String>? _porTitulo;

/// El nombre corto del juego de arcade o Neo Geo cuyo título es [titulo] («World Rally Championship» → «wrally»), o
/// null. Si hay varios (versiones y clones), el más corto, que suele ser el juego original. Con [empiezaPor], si no
/// hay uno con ese título justo, el de título más corto que empieza por él («World Rally» → «World Rally
/// Championship»): solo con la consola Arcade o Neo Geo elegida.
Future<String?> cortoArcadeDeTitulo(
  String titulo,
  String Function(String) normalizar, {
  bool empiezaPor = false,
}) async {
  final k = normalizar(tituloArcadeLimpio(titulo));
  if (k.isEmpty) return null;
  final lista = await _cargar();
  if (_porTitulo == null) {
    final m = <String, String>{};
    for (final e in lista.entries) {
      final t = normalizar(tituloArcadeLimpio(e.value.titulo));
      final ya = m[t];
      if (ya == null || e.key.length < ya.length || (e.key.length == ya.length && e.key.compareTo(ya) < 0)) {
        m[t] = e.key;
      }
    }
    _porTitulo = m;
  }
  final exacto = _porTitulo![k];
  if (exacto != null || !empiezaPor || k.length < 4) return exacto;
  String? mejor;
  for (final e in _porTitulo!.entries) {
    if (!e.key.startsWith('$k ')) continue;
    if (mejor == null || e.key.length < mejor.length || (e.key.length == mejor.length && e.key.compareTo(mejor) < 0)) {
      mejor = e.key;
    }
  }
  return mejor == null ? null : _porTitulo![mejor];
}

/// El título para buscar en las bases: sin lo de entre paréntesis ni la versión
/// («Thunder Hoop (ver. 1, checksum 02a09f7d)» → «Thunder Hoop»; «Metal Slug - Super Vehicle-001» se queda;
/// «The King of Fighters '98 - The Slugfest / King of…» → «The King of Fighters '98 - The Slugfest»).
String tituloArcadeLimpio(String t) {
  var s = t.split(' / ').first;
  s = s.replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}
