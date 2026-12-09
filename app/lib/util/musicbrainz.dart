// TotalTeca 2026 – datos de los CD de audio desde MusicBrainz (título, artista, año, género,
// pistas y código de barras). Solo se consulta con el identificador del disco; la carátula no se
// guarda en el catálogo: se muestra desde Cover Art Archive cuando hay conexión.
import 'dart:convert';
import 'dart:io';

import '../nucleo/catalogo.dart';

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

  /// «Artista - Álbum», como suele nombrarse un CD de audio.
  String get nombre => artista.isEmpty ? titulo : '$artista - $titulo';

  /// Texto para elegir entre varias ediciones del mismo disco.
  String get descripcion => [
    nombre,
    if (anio.isNotEmpty) anio,
    if (pais.isNotEmpty) pais,
    if (discos > 1) 'disco $disco de $discos',
    if (codigoBarras.isNotEmpty) 'código $codigoBarras',
  ].join(' · ');

  static String caratula(String idEdicion) => 'https://coverartarchive.org/release/$idEdicion/front-250';
}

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
    final artista = _artistas(r['artist-credit']);
    final fecha = '${r['date'] ?? (r['release-group'] as Map?)?['first-release-date'] ?? ''}';
    out.add(
      DiscoMB(
        idEdicion: '${r['id'] ?? ''}',
        titulo: '${r['title'] ?? ''}',
        artista: artista,
        anio: fecha.length >= 4 ? fecha.substring(0, 4) : '',
        genero: _genero(r),
        codigoBarras: '${r['barcode'] ?? ''}',
        pais: '${r['country'] ?? ''}',
        disco: (medio['position'] as num?)?.toInt() ?? 1,
        discos: medios.length,
        pistas: [
          for (final t in (medio['tracks'] as List? ?? const []).whereType<Map>())
            PistaMB(
              numero: (t['position'] as num?)?.toInt() ?? int.tryParse('${t['number']}') ?? 0,
              titulo: '${t['title'] ?? (t['recording'] as Map?)?['title'] ?? ''}',
              artista: _artistas(t['artist-credit']).isEmpty ? artista : _artistas(t['artist-credit']),
              ms: (t['length'] as num?)?.toInt() ?? 0,
            ),
        ],
      ),
    );
  }
  return out;
}

/// Resultado de una consulta: las ediciones encontradas, o el motivo de no tener ninguna.
class ConsultaMB {
  const ConsultaMB(this.discos, [this.problema = '']);
  final List<DiscoMB> discos;
  final String problema;
}

/// Busca el disco en MusicBrainz. Nunca lanza: sin conexión o sin datos devuelve el motivo.
Future<ConsultaMB> buscarEnMusicBrainz(String idDisco) async {
  if (idDisco.isEmpty) return const ConsultaMB([], 'No se pudo leer la tabla de contenidos del disco.');
  final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.https('musicbrainz.org', '/ws/2/discid/$idDisco', {
      'inc': 'recordings artist-credits release-groups genres',
      'fmt': 'json',
    });
    final pet = await cliente.getUrl(uri);
    pet.headers
      ..set(HttpHeaders.userAgentHeader, 'TotalTeca/1.0.0 (catalogador de discos)')
      ..set(HttpHeaders.acceptHeader, 'application/json');
    final resp = await pet.close().timeout(const Duration(seconds: 15));
    final cuerpo = await resp.transform(utf8.decoder).join();
    if (resp.statusCode == 404) return const ConsultaMB([], 'Este disco no está en MusicBrainz.');
    if (resp.statusCode != 200) return ConsultaMB([], 'MusicBrainz no respondió (código ${resp.statusCode}).');
    final discos = discosDesdeJson(jsonDecode(cuerpo) as Map<String, dynamic>, idDisco);
    return ConsultaMB(discos, discos.isEmpty ? 'Este disco no está en MusicBrainz.' : '');
  } catch (_) {
    return const ConsultaMB([], 'Sin conexión con MusicBrainz.');
  } finally {
    cliente.close(force: true);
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
      // El nombre de la pista pasa a ser su título: «01 - Al otro lado» (decidido por el usuario).
      final titulo = p.titulo.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      if (titulo.isNotEmpty) c.renombrar('entrada', e.id, '${p.numero.toString().padLeft(2, '0')} - $titulo');
      n++;
    }
  }

  recorrer(null);
  if (codigoBarrasActual.isEmpty && d.codigoBarras.isNotEmpty) c.ponerCodigoBarras(unidad, d.codigoBarras);
  return n;
}
