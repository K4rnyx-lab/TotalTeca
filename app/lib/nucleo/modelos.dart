// TotalTeca 2026 – datos que devuelve el núcleo (JSON de capi.h).
import '../util/formato.dart';
import '../idioma/idioma.dart';

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);
String _s(Object? v) => v is String ? v : '';
List<int> _ids(Object? v) => v is List && v.isNotEmpty ? [for (final x in v) _i(x)] : <int>[];

String _igual(String t) => t;

/// Carpeta de [ruta] (todo antes de la última «\») si termina en «\[nombre]»; si no, null.
String? _carpetaDe(String ruta, String nombre) {
  if (ruta.isEmpty || !ruta.endsWith(nombre)) return null;
  final i = ruta.length - nombre.length - 1;
  return i >= 0 && ruta.codeUnitAt(i) == 0x5C ? ruta.substring(0, i) : null;
}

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
      unidades = [for (final u in (j['units'] as List? ?? [])) _i(u)],
      unidadesDirectas = [for (final u in (j['direct_units'] as List? ?? [])) _i(u)],
      orden = _i(j['order']),
      discoVideo = _s(j['video_disc']);
  final int id;

  /// Disco de vídeo, por sus carpetas: 'dvd' (DVD-Vídeo), 'bluray' (película en Blu-ray), 'vcd'
  /// (Video CD o Super Video CD) o '' si no lo es.
  final String discoVideo;

  /// Posición en el orden manual del árbol (0 = sin orden propio).
  final int orden;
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
      ubicacionId = _i(j['location_id']),
      codigoBarras = _s(j['barcode']),
      codigo = _s(j['code']),
      precio = (j['price'] as num?)?.toDouble(),
      alias = _s(j['alias']),
      soloCarpetas = [
        for (final l in _s(j['only_paths']).split('\n'))
          if (l.isNotEmpty) l,
      ],
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      valoracion = _i(j['rating']),
      etiquetas = _ids(j['tags']),
      orden = _i(j['order']),
      discoVideo = _s(j['video_disc']);
  final int id;

  /// Disco de vídeo, por sus carpetas: 'dvd' (DVD-Vídeo), 'bluray' (película en Blu-ray), 'vcd'
  /// (Video CD o Super Video CD) o '' si no lo es.
  final String discoVideo;

  /// Posición en el orden manual del árbol (0 = sin orden propio).
  final int orden;
  final String nombre, etiqueta, serie, sistemaArchivos, rutaOrigen;

  /// Estrellas que le ha puesto el usuario (0 = sin valorar, 1–5).
  final int valoracion;

  /// Etiquetas propias (ids de [Etiqueta]).
  final List<int> etiquetas;

  /// Notas de la unidad (texto libre; es la «Descripción», que también trae CD Bank).
  String get notas => descripcion;
  final int tipoSoporte, capacidad, usado, libre;
  final String catalogada, modificada, descripcion, ubicacion, codigoBarras, codigo, alias;

  /// Precio (el de CD Bank; null si no tiene). Sin moneda: CD Bank no la guarda.
  final double? precio;

  /// El precio con dos decimales y coma («12,50»), o '' si no tiene.
  String get precioTexto => precio == null ? '' : decimal(precio!, 2);

  /// Ubicación asignada (0 = ninguna; [ubicacion] es su nombre).
  final int ubicacionId;

  /// Si no está vacía, la unidad solo incluye estas carpetas de [rutaOrigen] (con '/').
  final List<String> soloCarpetas;
  final int carpetas, archivos;
}

/// Qué es un resultado de Buscar.
enum ClaseResultado { entrada, unidad, grupo }

/// Un archivo o carpeta del catálogo (de tt_children o tt_search).
class Entrada {
  /// [compartir] devuelve una sola copia de los textos que se repiten (unidad, extensión, carpeta…): con cientos
  /// de miles de resultados de búsqueda, cada uno ocupaba su propia copia (n265).
  Entrada.desdeJson(Map<String, dynamic> j, [String Function(String) compartir = _igual])
    : id = _i(j['id']),
      unidad = _i(j['unit_id']),
      padre = j['parent_id'] == null ? null : _i(j['parent_id']),
      esCarpeta = j['is_dir'] == true,
      nombre = _s(j['name']),
      extension = compartir(_s(j['ext'])),
      tamano = _i(j['size']),
      fecha = _i(j['mtime']),
      tipo = compartir(_s(j['type'])),
      atributos = _i(j['attr']),
      duracion = _i(j['duration']),
      comentario = compartir(_s(j['comment'])),
      multimedia = Multimedia.desdeTexto(_s(j['media'])),
      nombresAlternativos = compartir(_s(j['aliases'])),
      nombreUnidad = compartir(_s(j['unit_name'])),
      _carpeta = compartir(_carpetaDe(_s(j['path']), _s(j['name'])) ?? ''),
      _rutaEntera = _carpetaDe(_s(j['path']), _s(j['name'])) == null && _s(j['path']).isNotEmpty ? _s(j['path']) : null,
      valoracion = _i(j['rating']),
      etiquetas = _ids(j['tags']),
      clase = ClaseResultado.entrada,
      dondeEsta = '';

  /// Una unidad o un grupo encontrado por su nombre en Buscar (pedido por el usuario el 28/12/2026: cualquier palabra
  /// del nombre de cualquier elemento). [id] es el de la unidad o el grupo; [dondeEsta], su grupo («Películas › DVD»).
  Entrada.contenedor({
    required this.clase,
    required this.id,
    required this.nombre,
    required this.dondeEsta,
    this.unidad = 0,
    this.tamano = 0,
    this.valoracion = 0,
    this.etiquetas = const [],
    this.tipo = '',
  }) : padre = null,
       esCarpeta = false,
       extension = '',
       fecha = 0,
       atributos = 0,
       duracion = 0,
       comentario = '',
       multimedia = Multimedia.desdeTexto(''),
       nombresAlternativos = '',
       nombreUnidad = '',
       _carpeta = '',
       _rutaEntera = null;

  /// Carpeta o archivo (lo normal), o una unidad o un grupo encontrados por su nombre en Buscar.
  final ClaseResultado clase;
  bool get esContenedor => clase != ClaseResultado.entrada;

  /// Solo en unidades y grupos de Buscar: grupo en el que están (vacío = en la raíz o sin grupo).
  final String dondeEsta;

  /// Catálogo abierto del que sale (Buscar en todos los catálogos abiertos); es un SesionCatalogo.
  Object? sesion;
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
  final String nombreUnidad;

  /// La ruta se guarda como su carpeta (compartida por todos sus archivos) y el nombre.
  final String _carpeta;
  final String? _rutaEntera;

  /// Ruta completa («Unidad:\carpeta\nombre»); solo en resultados de búsqueda.
  String get ruta => _rutaEntera ?? (_carpeta.isEmpty ? '' : '$_carpeta\\$nombre');
}

/// Propiedades de un archivo de audio o vídeo leídas de su cabecera al catalogar
/// (núcleo: media.hpp; se guardan como líneas «clave=valor»).
class Multimedia {
  const Multimedia._(this._d);
  factory Multimedia.desdeTexto(String t) {
    if (t.isEmpty) return Multimedia._({});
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
    1 => tr('Mono'),
    2 => tr('Estéreo'),
    6 => '5.1',
    8 => '7.1',
    _ => tr('{n} canales', {'n': canales}),
  };
  String get frecuenciaLegible =>
      frecuencia <= 0 ? '' : '${decimal(frecuencia / 1000, frecuencia % 1000 == 0 ? 0 : 1)} kHz';
  String get bitrateLegible => bitrate <= 0 ? '' : '$bitrate kbps';
}

class ResultadoImportacion {
  ResultadoImportacion.desdeJson(Map<String, dynamic> j)
    : grupos = _i(j['groups']),
      unidades = _i(j['units']),
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      bytes = _i(j['bytes']),
      conDiferencias = _i(j['mismatches']),
      alias = _i(j['aliases']),
      personas = _i(j['borrowers']),
      prestamos = _i(j['loans']);
  final int grupos, unidades, carpetas, archivos, bytes, conDiferencias, alias, personas, prestamos;
}

/// Lo exportado a CD Bank (tt_export_cdbank) y lo que CD Bank no tiene.
class ResultadoExportacionCdBank {
  ResultadoExportacionCdBank.desdeJson(Map<String, dynamic> j)
    : grupos = _i(j['groups']),
      unidades = _i(j['units']),
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      alias = _i(j['aliases']),
      personas = _i(j['borrowers']),
      prestamos = _i(j['loans']),
      ubicaciones = _i(j['locations']),
      ejemplares = _i(j['specimens']),
      perdidos = {
        'Comentarios de carpetas y archivos': _i(j['lost_entry_comments']),
        'Etiquetas': _i(j['lost_tags']),
        'Valoraciones (estrellas)': _i(j['lost_ratings']),
        'Datos de audio y vídeo': _i(j['lost_media']),
        'Nombres alternativos de carpetas': _i(j['lost_folder_aliases']),
        'Nombres alternativos de más (CD Bank muestra uno por archivo)': _i(j['lost_extra_aliases']),
        'Nombres alternativos de unidades': _i(j['lost_unit_aliases']),
        'Contacto y notas de las personas': _i(j['lost_borrower_contacts']),
        'Descripciones de ubicaciones': _i(j['lost_location_descriptions']),
        'Letras que CD Bank no tiene (salen como «?»)': _i(j['unmapped_chars']),
        'Textos recortados al largo máximo de CD Bank': _i(j['truncated']),
      },
      textosCambiados = _i(j['changed_texts']),
      cambios = [
        for (final c in (j['changes'] as List? ?? []))
          CambioCdBank(donde: _s((c as Map)['where']), que: _s(c['what']), original: _s(c['from']), queda: _s(c['to'])),
      ];
  final int grupos, unidades, carpetas, archivos, alias, personas, prestamos, ubicaciones, ejemplares;

  /// Qué no pasa a CD Bank y cuántos (con cuántos = 0, nada).
  final Map<String, int> perdidos;

  /// Textos que no pasan igual (letras que CD Bank no tiene o recortados): cuántos y la lista (como mucho 5.000).
  final int textosCambiados;
  final List<CambioCdBank> cambios;
}

/// Un texto que cambia al pasar a CD Bank.
class CambioCdBank {
  const CambioCdBank({required this.donde, required this.que, required this.original, required this.queda});

  /// Dónde está («UNIDAD1:\Música», el grupo…), qué es («Archivo», «Carpeta», «Notas de la unidad»…), cómo está
  /// en TotalTeca y cómo queda en CD Bank.
  final String donde, que, original, queda;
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
        for (final u in (j['same_volume'] as List? ?? []))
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
      etiqueta = _s(j['label']),
      legible = j['readable'] == true,
      preparando = j['preparing'] == true,
      nombre = _s(j['name']);
  final String raiz;

  /// Hay un disco pero aún está arrancando (girando): se lee en cuanto esté listo (lectores USB de Android).
  final bool preparando;
  final bool conDisco, enBlanco, conDatos;

  /// Se puede leer (pistas de audio o un sistema de archivos que se entiende).
  final bool legible;

  /// Nombre del lector (los USB de Android: «ASUS SDRW-08D2S-U»).
  final String nombre;

  /// «CD-R», «DVD+RW»… (vacío si no se sabe).
  final String tipoDisco;
  final int capacidadEnBlanco, pistasAudio, duracionAudio;
  final String etiqueta;
}

/// Tipo de duplicado (ver tt_duplicates).
enum TipoDuplicado {
  nombreYTamano(/*tr*/ 'Mismo nombre y tamaño'),
  tamano(/*tr*/ 'Mismo tamaño'),
  carpeta(/*tr*/ 'Carpeta duplicada');

  const TipoDuplicado(this._nombre);
  final String _nombre;

  String get nombre => tr(_nombre);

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

// --- Préstamos y ubicaciones -----------------------------------------------------

/// Dónde está guardado un disco («Estantería 2», «Caja azul»…).
class Ubicacion {
  Ubicacion.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      nombre = _s(j['name']),
      descripcion = _s(j['description']),
      unidades = _i(j['units']);
  final int id;
  final String nombre, descripcion;

  /// Cuántas unidades hay en ella.
  final int unidades;
}

/// Una persona a la que se prestan discos.
class Persona {
  Persona.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      nombre = _s(j['name']),
      contacto = _s(j['contact']),
      notas = _s(j['notes']),
      activos = _i(j['active']),
      prestamos = _i(j['loans']);
  final int id;
  final String nombre, contacto, notas;

  /// Préstamos sin devolver y en total.
  final int activos, prestamos;
}

/// Un préstamo de una unidad. Fechas «aaaa-mm-dd».
class Prestamo {
  Prestamo.desdeJson(Map<String, dynamic> j)
    : id = _i(j['id']),
      unidad = _i(j['unit_id']),
      nombreUnidad = _s(j['unit_name']),
      persona = _i(j['borrower_id']),
      nombrePersona = _s(j['borrower_name']),
      prestadoEl = _s(j['lent_at']),
      devolverEl = _s(j['due_at']),
      devueltoEl = j['returned_at'] == null ? null : _s(j['returned_at']),
      notas = _s(j['notes']),
      meLoPrestaron = _i(j['direction']) == 1,
      vencido = j['overdue'] == true;
  final int id, unidad, persona;

  /// Me lo prestó la persona (en CD Bank, «de»); si no, lo presté yo.
  final bool meLoPrestaron;
  final String nombreUnidad, nombrePersona, prestadoEl, devolverEl, notas;

  /// null = sigue prestado.
  final String? devueltoEl;

  /// Sigue prestado y ya pasó la fecha de devolución.
  final bool vencido;
  bool get activo => devueltoEl == null;
}

/// Qué préstamos pedir a `Catalogo.prestamos`.
enum ConsultaPrestamos { activos, vencidos, deUnidad, todos }

/// Una fila de la vista previa (o del resultado) de importar préstamos y ubicaciones.
class AccionImportacion {
  AccionImportacion.desdeJson(Map<String, dynamic> j)
    : tipo = _s(j['kind']),
      accion = _s(j['action']),
      nombre = _s(j['name']),
      detalle = _s(j['detail']),
      fila = _i(j['row']);

  /// location, borrower, unit o loan.
  final String tipo;

  /// add, update, same o skip.
  final String accion;
  final String nombre, detalle;

  /// Fila de la hoja (0 = deducida de otra fila).
  final int fila;

  String get tipoLegible => switch (tipo) {
    'location' => tr('Ubicación'),
    'borrower' => tr('Persona'),
    'unit' => tr('Unidad'),
    'loan' => tr('Préstamo'),
    _ => '—',
  };

  String get accionLegible => switch (accion) {
    'add' => tr('Se añade'),
    'update' => tr('Se actualiza'),
    'same' => tr('Ya está igual'),
    _ => tr('No se importa'),
  };
}

class ResultadoImportacionPrestamos {
  ResultadoImportacionPrestamos.desdeJson(Map<String, dynamic> j)
    : anadir = _i(j['add']),
      actualizar = _i(j['update']),
      iguales = _i(j['same']),
      omitir = _i(j['skip']),
      acciones = [
        for (final a in (j['actions'] as List? ?? const [])) AccionImportacion.desdeJson(a as Map<String, dynamic>),
      ];
  final int anadir, actualizar, iguales, omitir;
  final List<AccionImportacion> acciones;

  /// Hay algo que cambiar en el catálogo.
  bool get hayCambios => anadir + actualizar > 0;
}

// --- Comparar una unidad con lo catalogado -----------------------------------------

/// Qué le pasa a un elemento al comparar.
enum Diferencia { nuevo, eliminado, cambiado, igual }

/// Un archivo o carpeta comparado (distinto o igual en el disco y en el catálogo). Ruta relativa con «/».
class ElementoComparado {
  ElementoComparado.desdeJson(Map<String, dynamic> j, this.diferencia)
    : ruta = _s(j['path']),
      esCarpeta = j['is_dir'] == true,
      tamanoAntes = diferencia == Diferencia.nuevo ? 0 : _i(j['size_before'] ?? j['size']),
      tamanoAhora = diferencia == Diferencia.eliminado ? 0 : _i(j['size_now'] ?? j['size']),
      fechaAntes = diferencia == Diferencia.nuevo ? 0 : _i(j['mtime_before'] ?? j['mtime']),
      fechaAhora = diferencia == Diferencia.eliminado ? 0 : _i(j['mtime_now'] ?? j['mtime']);
  final Diferencia diferencia;
  final String ruta;
  final bool esCarpeta;

  /// En el catálogo (antes) y en el disco (ahora). Fechas en segundos desde 1970.
  final int tamanoAntes, tamanoAhora, fechaAntes, fechaAhora;

  String get nombre => ruta.split('/').last;

  /// Carpeta en la que está («\» si está en la raíz), con «\» como en Windows.
  String get carpeta {
    final k = ruta.lastIndexOf('/');
    return k <= 0 ? '\\' : '\\${ruta.substring(0, k).replaceAll('/', '\\')}';
  }

  bool get cambiaTamano => diferencia == Diferencia.cambiado && tamanoAntes != tamanoAhora;
  bool get cambiaFecha => diferencia == Diferencia.cambiado && (fechaAntes - fechaAhora).abs() > 2;
}

/// Resultado de comparar una unidad conectada con su versión del catálogo.
class Comparacion {
  Comparacion.desdeJson(Map<String, dynamic> j)
    : unidad = _i(j['unit_id']),
      nombreUnidad = _s(j['unit_name']),
      ruta = _s(j['path']),
      leidos = _i(j['items']),
      errores = _i(j['errors']),
      otroOrigen = j['scope_mismatch'] == true,
      aviso = _s(j['warning']),
      iguales = _i(j['unchanged']),
      bytesIguales = _i(j['unchanged_bytes']),
      nNuevos = _i(j['added_count']),
      nEliminados = _i(j['removed_count']),
      nCambiados = _i(j['changed_count']),
      recortada = j['truncated'] == true,
      nuevos = [
        for (final x in (j['added'] as List? ?? const []))
          ElementoComparado.desdeJson(x as Map<String, dynamic>, Diferencia.nuevo),
      ],
      eliminados = [
        for (final x in (j['removed'] as List? ?? const []))
          ElementoComparado.desdeJson(x as Map<String, dynamic>, Diferencia.eliminado),
      ],
      cambiados = [
        for (final x in (j['changed'] as List? ?? const []))
          ElementoComparado.desdeJson(x as Map<String, dynamic>, Diferencia.cambiado),
      ],
      igualesLista = [
        for (final x in (j['same'] as List? ?? const []))
          ElementoComparado.desdeJson(x as Map<String, dynamic>, Diferencia.igual),
      ];
  final int unidad;
  final String nombreUnidad, ruta;
  final int leidos, errores;

  /// Se ha leído otra carpeta distinta de la que se catalogó ([aviso] lo explica).
  final bool otroOrigen;
  final String aviso;
  final int iguales, bytesIguales;

  /// Totales (las listas se recortan a 100.000 si hay más: [recortada]).
  final int nNuevos, nEliminados, nCambiados;
  final bool recortada;
  final List<ElementoComparado> nuevos, eliminados, cambiados;

  /// Los iguales (hasta 100.000; [iguales] dice cuántos son en total).
  final List<ElementoComparado> igualesLista;

  bool get sinCambios => nNuevos + nEliminados + nCambiados == 0;
}
