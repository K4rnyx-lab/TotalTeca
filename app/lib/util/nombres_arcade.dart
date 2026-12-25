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

/// El título para buscar en las bases: sin lo de entre paréntesis ni la versión
/// («Thunder Hoop (ver. 1, checksum 02a09f7d)» → «Thunder Hoop»; «Metal Slug - Super Vehicle-001» se queda;
/// «The King of Fighters '98 - The Slugfest / King of…» → «The King of Fighters '98 - The Slugfest»).
String tituloArcadeLimpio(String t) {
  var s = t.split(' / ').first;
  s = s.replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}
