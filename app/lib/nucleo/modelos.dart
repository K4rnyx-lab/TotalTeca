// TotalTeca 2026 – datos que devuelve el núcleo (JSON de capi.h).

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);
String _s(Object? v) => v is String ? v : '';
List<int> _ids(Object? v) => [for (final x in (v is List ? v : const [])) _i(x)];

/// Etiqueta propia del usuario («Favoritos», «Revisar»…) para unidades, carpetas y archivos.
class Etiqueta {
  const Etiqueta({required this.id, required this.nombre, this.color = 0, this.usos = 0});
  Etiqueta.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      nombre = _s(j['name']),
      color = _i(j['color']),
      usos = _i(j['uses']);
  final int id;
  final String nombre;

  /// Color ARGB (0 = el de por defecto).
  final int color;

  /// Unidades, carpetas y archivos que la llevan.
  final int usos;
}

class Estadisticas {
  Estadisticas.desdeJson(Map<String, dynamic> j)
    : grupos = _i(j['groups']),
      unidades = _i(j['units']),
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      bytes = _i(j['bytes']),
      creado = _s(j['created']);
  const Estadisticas.vacias() : grupos = 0, unidades = 0, carpetas = 0, archivos = 0, bytes = 0, creado = '';
  final int grupos, unidades, carpetas, archivos, bytes;

  /// Cuándo se creó el catálogo (vacío en los creados antes de anotarlo).
  final String creado;
}

class Grupo {
  Grupo.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      padre = j['parent_id'] == null ? null : _i(j['parent_id']),
      nombre = _s(j['name']),
      descripcion = _s(j['description']),
      creado = _s(j['created']),
      modificado = _s(j['modified']),
      unidades = [for (final u in (j['units'] as List? ?? const [])) _i(u)],
      unidadesDirectas = [for (final u in (j['direct_units'] as List? ?? const [])) _i(u)];
  final int id;
  final int? padre;
  final String nombre, descripcion;

  /// Fechas (ISO) de creación y último cambio; vacías en grupos de catálogos antiguos.
  final String creado, modificado;

  /// Unidades del grupo y de sus subgrupos (para totales).
  final List<int> unidades;

  /// Solo las puestas directamente en este grupo (para el árbol).
  final List<int> unidadesDirectas;
}

class Unidad {
  Unidad.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      nombre = _s(j['name']),
      etiqueta = _s(j['label']),
      serie = _s(j['serial']),
      sistemaArchivos = _s(j['filesystem']),
      rutaOrigen = _s(j['source_path']),
      tipoSoporte = _i(j['media_type']),
      capacidad = _i(j['capacity']),
      usado = _i(j['used']),
      libre = _i(j['free']),
      catalogada = _s(j['cataloged_at']),
      modificada = _s(j['modified_at']),
      descripcion = _s(j['description']),
      ubicacion = _s(j['location']),
      codigoBarras = _s(j['barcode']),
      codigo = _s(j['code']),
      alias = _s(j['alias']),
      soloCarpetas = [
        for (final l in _s(j['only_paths']).split('\n'))
          if (l.isNotEmpty) l,
      ],
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      valoracion = _i(j['rating']),
      etiquetas = _ids(j['tags']);
  final int id;
  final String nombre, etiqueta, serie, sistemaArchivos, rutaOrigen;

  /// Estrellas que le ha puesto el usuario (0 = sin valorar, 1–5).
  final int valoracion;

  /// Etiquetas propias (ids de [Etiqueta]).
  final List<int> etiquetas;

  /// Notas de la unidad (texto libre; es la «Descripción», que también trae CD Bank).
  String get notas => descripcion;
  final int tipoSoporte, capacidad, usado, libre;
  final String catalogada, modificada, descripcion, ubicacion, codigoBarras, codigo, alias;

  /// Si no está vacía, la unidad solo incluye estas carpetas de [rutaOrigen] (con '/').
  final List<String> soloCarpetas;
  final int carpetas, archivos;
}

/// Un archivo o carpeta del catálogo (de tt_children o tt_search).
class Entrada {
  Entrada.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      unidad = _i(j['unit_id']),
      padre = j['parent_id'] == null ? null : _i(j['parent_id']),
      esCarpeta = j['is_dir'] == true,
      nombre = _s(j['name']),
      extension = _s(j['ext']),
      tamano = _i(j['size']),
      fecha = _i(j['mtime']),
      tipo = _s(j['type']),
      atributos = _i(j['attr']),
      duracion = _i(j['duration']),
      comentario = _s(j['comment']),
      multimedia = Multimedia.desdeTexto(_s(j['media'])),
      nombresAlternativos = _s(j['aliases']),
      nombreUnidad = _s(j['unit_name']),
      ruta = _s(j['path']),
      valoracion = _i(j['rating']),
      etiquetas = _ids(j['tags']);
  final int id, unidad;

  /// Estrellas que le ha puesto el usuario (0 = sin valorar, 1–5). Se pueden poner al día
  /// sin volver a leer la entrada (resultados de búsqueda tras valorar o etiquetar).
  int valoracion;

  /// Etiquetas propias (ids de [Etiqueta]).
  List<int> etiquetas;
  final int? padre;
  final bool esCarpeta;
  final String nombre, extension;
  final int tamano;

  /// Segundos desde 1970 (0 = sin fecha).
  final int fecha;
  final String tipo;

  /// Atributos (1 solo lectura, 2 oculto, 4 sistema, 16 carpeta, 32 archivo), como en Windows.
  final int atributos;

  /// Milisegundos (pistas de Audio CD; 0 si no se sabe).
  final int duracion;
  final String comentario;

  /// Propiedades y etiquetas de audio y vídeo (vacío si no es multimedia o no se leyeron).
  final Multimedia multimedia;

  /// Nombres alternativos, separados por «; ».
  final String nombresAlternativos;

  /// Solo en resultados de búsqueda.
  final String nombreUnidad, ruta;
}

/// Propiedades de un archivo de audio o vídeo leídas de su cabecera al catalogar
/// (núcleo: media.hpp; se guardan como líneas «clave=valor»).
class Multimedia {
  const Multimedia._(this._d);
  factory Multimedia.desdeTexto(String t) {
    if (t.isEmpty) return const Multimedia._({});
    final d = <String, String>{};
    for (final l in t.split('\n')) {
      final i = l.indexOf('=');
      if (i > 0) d[l.substring(0, i)] = l.substring(i + 1);
    }
    return Multimedia._(d);
  }
  final Map<String, String> _d;

  bool get vacia => _d.isEmpty;
  int _n(String k) => int.tryParse(_d[k] ?? '') ?? 0;
  int get ancho => _n('w');
  int get alto => _n('h');
  String get codecVideo => _d['v'] ?? '';
  String get codecAudio => _d['a'] ?? '';
  int get canales => _n('ch');
  int get frecuencia => _n('hz');
  int get bitrate => _n('br');
  String get titulo => _d['ti'] ?? '';
  String get artista => _d['ar'] ?? '';
  String get album => _d['al'] ?? '';
  String get anio => _d['y'] ?? '';
  String get genero => _d['g'] ?? '';

  /// Edición de MusicBrainz (CD de audio), para mostrar la carátula.
  String get idMusicBrainz => _d['mb'] ?? '';

  /// Copia con estos valores (los vacíos no cambian nada).
  Multimedia con(Map<String, String> v) => Multimedia._({
    ..._d,
    for (final e in v.entries)
      if (e.value.trim().isNotEmpty) e.key: e.value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim(),
  });

  /// Como lo guarda el núcleo: «clave=valor» por líneas.
  String aTexto() => [for (final e in _d.entries) '${e.key}=${e.value}'].join('\n');

  String get resolucion => ancho > 0 && alto > 0 ? '$ancho × $alto' : '';
  String get canalesLegible => switch (canales) {
    0 => '',
    1 => 'Mono',
    2 => 'Estéreo',
    6 => '5.1',
    8 => '7.1',
    _ => '$canales canales',
  };
  String get frecuenciaLegible => frecuencia <= 0
      ? ''
      : '${(frecuencia / 1000).toStringAsFixed(frecuencia % 1000 == 0 ? 0 : 1).replaceAll('.', ',')} kHz';
  String get bitrateLegible => bitrate <= 0 ? '' : '$bitrate kbps';
}

class ResultadoImportacion {
  ResultadoImportacion.desdeJson(Map<String, dynamic> j)
    : grupos = _i(j['groups']),
      unidades = _i(j['units']),
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      bytes = _i(j['bytes']),
      conDiferencias = _i(j['mismatches']);
  final int grupos, unidades, carpetas, archivos, bytes, conDiferencias;
}

/// Lo que pasaría al leer una ruta (tt_scan_plan), sin cambiar nada.
class PlanLectura {
  PlanLectura.desdeJson(Map<String, dynamic> j)
    : etiqueta = _s(j['label']),
      serie = _s(j['serial']),
      sistemaArchivos = _s(j['filesystem']),
      rutaOrigen = _s(j['source_path']),
      soloCarpetas = [
        for (final l in _s(j['only_paths']).split('\n'))
          if (l.isNotEmpty) l,
      ],
      elementos = _i(j['items']),
      errores = _i(j['errors']),
      unidadCoincidente = _i(j['match_unit_id']),
      mismoVolumen = [
        for (final u in (j['same_volume'] as List? ?? const []))
          (id: _i(u['id']), nombre: _s(u['name']), ruta: _s(u['source_path'])),
      ],
      cambios = j['plan'] is Map ? CambiosLectura._(j['plan'] as Map<String, dynamic>) : null;
  final String etiqueta, serie, sistemaArchivos, rutaOrigen;
  final List<String> soloCarpetas;
  final int elementos, errores;

  /// 0 si la ruta no está catalogada todavía.
  final int unidadCoincidente;
  final List<({int id, String nombre, String ruta})> mismoVolumen;
  final CambiosLectura? cambios;
}

class CambiosLectura {
  CambiosLectura._(Map<String, dynamic> j)
    : nuevos = _i(j['added']),
      quitados = _i(j['removed']),
      modificados = _i(j['modified']),
      iguales = _i(j['unchanged']),
      ambitoDistinto = j['scope_mismatch'] == true,
      aviso = _s(j['warning']);
  final int nuevos, quitados, modificados, iguales;
  final bool ambitoDistinto;
  final String aviso;
}

/// Una unidad conectada (de tt_volume_of).
class Volumen {
  Volumen.desdeJson(Map<String, dynamic> j)
    : raiz = _s(j['root']),
      etiqueta = _s(j['label']),
      serie = _s(j['serial']),
      sistemaArchivos = _s(j['filesystem']),
      tipoSoporte = _i(j['media_type']),
      capacidad = _i(j['capacity']),
      libre = _i(j['free']),
      externa = j['external'] == true;
  final String raiz, etiqueta, serie, sistemaArchivos;
  final int tipoSoporte, capacidad, libre;

  /// Conectada por USB, FireWire o lector de tarjetas: se puede quitar con seguridad.
  final bool externa;
}

/// Un lector de CD/DVD/Blu-ray y lo que tiene dentro.
class Lector {
  Lector.desdeJson(Map<String, dynamic> j)
    : raiz = _s(j['root']),
      conDisco = j['media'] == true,
      enBlanco = j['blank'] == true,
      tipoDisco = _s(j['profile_name']),
      capacidadEnBlanco = _i(j['blank_capacity']),
      pistasAudio = _i(j['audio_tracks']),
      conDatos = j['data_tracks'] == true,
      duracionAudio = _i(j['audio_ms']),
      etiqueta = _s(j['label']);
  final String raiz;
  final bool conDisco, enBlanco, conDatos;

  /// «CD-R», «DVD+RW»… (vacío si no se sabe).
  final String tipoDisco;
  final int capacidadEnBlanco, pistasAudio, duracionAudio;
  final String etiqueta;
}

/// Tipo de duplicado (ver tt_duplicates).
enum TipoDuplicado {
  nombreYTamano('Mismo nombre y tamaño'),
  tamano('Mismo tamaño'),
  carpeta('Carpeta duplicada');

  const TipoDuplicado(this.nombre);
  final String nombre;

  static TipoDuplicado desdeClave(String k) => switch (k) {
    'size' => tamano,
    'folder' => carpeta,
    _ => nombreYTamano,
  };
}

/// Una copia de un grupo de duplicados.
class CopiaDuplicada {
  CopiaDuplicada.desdeJson(Map<String, dynamic> j)
    : entrada = _i(j['entry_id']),
      unidad = _i(j['unit_id']),
      nombreUnidad = _s(j['unit_name']),
      padre = j['parent_id'] == null ? null : _i(j['parent_id']),
      ruta = _s(j['path']),
      rutaEnUnidad = _s(j['relative']),
      tamano = _i(j['size']),
      fecha = _i(j['mtime']),
      archivos = _i(j['files']);
  final int entrada, unidad, tamano, fecha, archivos;

  /// Carpeta que la contiene (null = raíz de la unidad).
  final int? padre;

  /// «Unidad:\carpeta\archivo» y, sin la unidad, «\carpeta\archivo».
  final String nombreUnidad, ruta, rutaEnUnidad;

  String get nombre {
    final k = ruta.lastIndexOf('\\');
    return k < 0 ? ruta : ruta.substring(k + 1);
  }

  /// Carpeta en la que está, dentro de la unidad («\» si está en la raíz).
  String get ubicacion {
    final k = rutaEnUnidad.lastIndexOf('\\');
    return k <= 0 ? '\\' : rutaEnUnidad.substring(0, k);
  }
}

/// Archivos o carpetas iguales en varios sitios.
class GrupoDuplicados {
  GrupoDuplicados.desdeJson(Map<String, dynamic> j)
    : tipo = TipoDuplicado.desdeClave(_s(j['kind'])),
      nombre = _s(j['name']),
      tamano = _i(j['size']),
      archivos = _i(j['files']),
      ahorro = _i(j['wasted']),
      copias = [for (final c in (j['items'] as List? ?? const [])) CopiaDuplicada.desdeJson(c as Map<String, dynamic>)];
  final TipoDuplicado tipo;
  final String nombre;

  /// Tamaño de cada copia; en carpetas, también cuántos archivos tiene cada una.
  final int tamano, archivos;

  /// Espacio que se liberaría dejando una sola copia.
  final int ahorro;
  final List<CopiaDuplicada> copias;
}

class ResultadoDuplicados {
  ResultadoDuplicados.desdeJson(Map<String, dynamic> j)
    : encontrados = _i(j['groups_found']),
      ahorroTotal = _i(j['total_wasted']),
      copiasDeMas = _i(j['duplicate_items']),
      grupos = [
        for (final g in (j['groups'] as List? ?? const [])) GrupoDuplicados.desdeJson(g as Map<String, dynamic>),
      ];

  /// Grupos encontrados (puede haber más que en [grupos] si se puso un límite).
  final int encontrados;

  /// Espacio que se liberaría y copias que sobran, de los grupos de [grupos].
  final int ahorroTotal, copiasDeMas;
  final List<GrupoDuplicados> grupos;
}
