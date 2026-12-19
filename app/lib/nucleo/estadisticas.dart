// TotalTeca 2026 – estadísticas detalladas del catálogo (ver tt_stats_detail) y cálculos de la
// pantalla Estadísticas: porcentajes, medida elegida y textos de la ayuda al pasar el ratón.
import '../util/formato.dart';
import '../idioma/idioma.dart';

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);
String _s(Object? v) => v is String ? v : '';

/// Qué se mide en los gráficos: nº de archivos o tamaño.
enum Medida { archivos, tamano }

/// Apartados de Estadísticas: se eligen en la pantalla y son los que salen en el informe
/// (el bit es el mismo que usa el núcleo en `tt_report_stats_ex`).
enum ApartadoEstadisticas {
  totales(/*tr*/ 'Totales', 1),
  tipos(/*tr*/ 'Tipos de archivo', 2),
  extensiones(/*tr*/ 'Extensiones', 4),
  soportes(/*tr*/ 'Soportes', 8),
  grupos(/*tr*/ 'Grupos', 16),
  anios(/*tr*/ 'Años', 32),
  mayores(/*tr*/ 'Unidades más grandes', 64);

  const ApartadoEstadisticas(this._nombre, this.bit);
  final String _nombre;

  String get nombre => tr(_nombre);
  final int bit;

  bool en(int apartados) => apartados & bit != 0;
}

/// Categorías de archivo, en el orden del núcleo (y de los colores del gráfico).
final _categoriasEstadisticasPorIdioma = PorIdioma<List<(String, String)>>(
  () => <(String, String)>[
    ('video', tr('Vídeo')),
    ('audio', tr('Audio')),
    ('image', tr('Imágenes')),
    ('document', tr('Documentos')),
    ('archive', tr('Comprimidos')),
    ('program', tr('Programas')),
    ('other', tr('Otros')),
  ],
);
List<(String, String)> get categoriasEstadisticas => _categoriasEstadisticasPorIdioma.valor;

/// Un dato de un gráfico: una categoría, extensión, soporte, grupo, año o unidad.
class Barra {
  Barra.desdeJson(Map<String, dynamic> j)
    : clave = _s(j['key']).isNotEmpty ? _s(j['key']) : _s(j['name']),
      id = _i(j['id']),
      bluray = j['bluray'] == true,
      unidades = _i(j['units']),
      archivos = _i(j['files']),
      bytes = _i(j['bytes']),
      capacidad = _i(j['capacity']),
      soporte = _i(j['media_type']);
  const Barra(
    this.clave, {
    this.id = 0,
    this.bluray = false,
    this.unidades = 0,
    this.archivos = 0,
    this.bytes = 0,
    this.capacidad = 0,
    this.soporte = 0,
  });

  /// Extensión, nombre del grupo o de la unidad, clave de la categoría…
  final String clave;

  /// Tipo de soporte (en «por soporte»), año (0 = sin fecha), id del grupo o de la unidad.
  final int id;
  final bool bluray;
  final int unidades, archivos, bytes, capacidad;

  /// Tipo de soporte de la unidad (solo en «unidades más grandes»).
  final int soporte;

  int valor(Medida m) => m == Medida.archivos ? archivos : bytes;
}

class EstadisticasDetalle {
  EstadisticasDetalle.desdeJson(Map<String, dynamic> j)
    : grupos = _i(j['groups']),
      unidades = _i(j['units']),
      carpetas = _i(j['folders']),
      archivos = _i(j['files']),
      bytes = _i(j['bytes']),
      categorias = _lista(j['categories']),
      extensiones = _lista(j['extensions']),
      soportes = _lista(j['media']),
      porGrupo = _lista(j['by_group']),
      anios = _lista(j['years']),
      mayores = _lista(j['largest_units']);
  const EstadisticasDetalle({
    this.grupos = 0,
    this.unidades = 0,
    this.carpetas = 0,
    this.archivos = 0,
    this.bytes = 0,
    this.categorias = const [],
    this.extensiones = const [],
    this.soportes = const [],
    this.porGrupo = const [],
    this.anios = const [],
    this.mayores = const [],
  });

  static List<Barra> _lista(Object? v) => [
    for (final b in (v as List? ?? const [])) Barra.desdeJson(b as Map<String, dynamic>),
  ];

  final int grupos, unidades, carpetas, archivos, bytes;
  final List<Barra> categorias, extensiones, soportes, porGrupo, anios, mayores;

  int total(Medida m) => m == Medida.archivos ? archivos : bytes;

  /// Las [n] extensiones con más archivos o más tamaño, de más a menos.
  List<Barra> extensionesPor(Medida m, {int n = 15}) {
    final l = [...extensiones]
      ..sort((a, z) {
        final d = z.valor(m).compareTo(a.valor(m));
        return d != 0 ? d : a.clave.compareTo(z.clave);
      });
    return l.take(n).toList();
  }

  /// Años con fecha, de más antiguo a más nuevo (los archivos sin fecha van aparte: [sinFecha]).
  List<Barra> get aniosConFecha => [
    for (final a in anios)
      if (a.id > 0) a,
  ];
  Barra? get sinFecha => anios.where((a) => a.id == 0).firstOrNull;
}

/// «12,5 %» (con una cifra decimal; «<0,1 %» si es muy poco pero no cero).
String porcentaje(int parte, int total) {
  if (total <= 0 || parte <= 0) return conPorcentaje('0');
  final p = parte * 100 / total;
  if (p < 0.05) return conPorcentaje('<${decimal(0.1, 1)}');
  if (p >= 99.95 && parte < total) return conPorcentaje('>${decimal(99.9, 1)}');
  final s = decimal(p, 1);
  return conPorcentaje(s.endsWith('0') ? s.substring(0, s.length - 2) : s);
}

/// Fracción de 0 a 1 (para el largo de las barras).
double fraccion(int parte, int maximo) => maximo <= 0 ? 0 : (parte / maximo).clamp(0.0, 1.0);

/// El valor en la medida elegida: «1.234 archivos» o «4,7 GB».
String valorLegible(int v, Medida m) => m == Medida.archivos ? cuenta(v, 'archivo', 'archivos') : tamanoLegible(v);

/// Texto de la ayuda al pasar el ratón por una barra: los dos valores exactos y su parte del total.
String ayudaBarra(String titulo, Barra b, EstadisticasDetalle d, {bool conUnidades = false}) {
  final l = <String>[
    titulo,
    tr('{x} ({x2} de los archivos)', {
      'x': cuenta(b.archivos, 'archivo', 'archivos'),
      'x2': porcentaje(b.archivos, d.archivos),
    }),
    tr('{bytes} · {bytes2} bytes ({x} del tamaño)', {
      'bytes': tamanoLegible(b.bytes),
      'bytes2': miles(b.bytes),
      'x': porcentaje(b.bytes, d.bytes),
    }),
    if (conUnidades) cuenta(b.unidades, 'unidad', 'unidades'),
  ];
  return l.join('\n');
}

/// Nombre de la extensión para mostrar: «.mp3» o «(sin extensión)».
String nombreExtension(String e) => e.isEmpty ? tr('(sin extensión)') : '.$e';

/// Nombre de la categoría para mostrar.
String nombreCategoria(String clave) =>
    categoriasEstadisticas.firstWhere((c) => c.$1 == clave, orElse: () => (clave, tr('Otros'))).$2;
