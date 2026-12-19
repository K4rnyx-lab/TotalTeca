// TotalTeca 2026 – búsquedas guardadas de la pantalla Buscar (con nombre y todos sus filtros).
// Se guardan en los ajustes, así que sirven para todos los catálogos. No tienen nada que ver
// con el historial de búsquedas recientes (que solo guarda el texto).
import '../idioma/idioma.dart';

/// Dónde buscar.
enum AmbitoBusqueda { todo, unidad, carpeta }

class BusquedaGuardada {
  const BusquedaGuardada({
    required this.nombre,
    this.texto = '',
    this.ambito = AmbitoBusqueda.todo,
    this.unidad = '',
    this.que = 0,
    this.categorias = const [],
    this.extensiones = '',
    this.tamanoMin = '',
    this.tamanoMax = '',
    this.unidadTamano = 'MB',
    this.limite = 1000,
    this.etiquetas = const [],
    this.valoracionMin = 0,
  });

  final String nombre;

  /// Lo escrito en la barra de búsqueda.
  final String texto;
  final AmbitoBusqueda ambito;

  /// Nombre de la unidad (con [AmbitoBusqueda.unidad]): se guarda el nombre y no el número
  /// interno, porque la búsqueda sirve para cualquier catálogo.
  final String unidad;

  /// 0 = todo, 1 = archivos, 2 = carpetas.
  final int que;
  final List<String> categorias;
  final String extensiones;

  /// Tamaños tal como se escribieron («1,5») y su unidad (KB, MB o GB).
  final String tamanoMin, tamanoMax, unidadTamano;
  final int limite;

  /// Etiquetas que deben llevar (por nombre, para servir en cualquier catálogo) y estrellas mínimas.
  final List<String> etiquetas;
  final int valoracionMin;

  BusquedaGuardada conNombre(String n) => BusquedaGuardada(
    nombre: n,
    texto: texto,
    ambito: ambito,
    unidad: unidad,
    que: que,
    categorias: categorias,
    extensiones: extensiones,
    tamanoMin: tamanoMin,
    tamanoMax: tamanoMax,
    unidadTamano: unidadTamano,
    limite: limite,
    etiquetas: etiquetas,
    valoracionMin: valoracionMin,
  );

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'texto': texto,
    'ambito': ambito.name,
    if (unidad.isNotEmpty) 'unidad': unidad,
    'que': que,
    'categorias': categorias,
    'extensiones': extensiones,
    'tamano_min': tamanoMin,
    'tamano_max': tamanoMax,
    'unidad_tamano': unidadTamano,
    'limite': limite,
    if (etiquetas.isNotEmpty) 'etiquetas': etiquetas,
    if (valoracionMin > 0) 'valoracion_min': valoracionMin,
  };

  static BusquedaGuardada? fromJson(Object? o) {
    if (o is! Map) return null;
    final nombre = o['nombre'];
    if (nombre is! String || nombre.trim().isEmpty) return null;
    final ut = o['unidad_tamano'];
    final que = (o['que'] as num?)?.toInt() ?? 0;
    return BusquedaGuardada(
      nombre: nombre,
      texto: o['texto'] as String? ?? '',
      ambito: AmbitoBusqueda.values.asNameMap()[o['ambito']] ?? AmbitoBusqueda.todo,
      unidad: o['unidad'] as String? ?? '',
      que: que < 0 || que > 2 ? 0 : que,
      categorias: [
        for (final c in o['categorias'] as List? ?? const [])
          if (c is String) c,
      ],
      extensiones: o['extensiones'] as String? ?? '',
      tamanoMin: o['tamano_min'] as String? ?? '',
      tamanoMax: o['tamano_max'] as String? ?? '',
      unidadTamano: const ['KB', 'MB', 'GB'].contains(ut) ? ut as String : 'MB',
      limite: (o['limite'] as num?)?.toInt() ?? 1000,
      etiquetas: [
        for (final t in o['etiquetas'] as List? ?? const [])
          if (t is String) t,
      ],
      valoracionMin: ((o['valoracion_min'] as num?)?.toInt() ?? 0).clamp(0, 5),
    );
  }

  /// Resumen de una línea por filtro, para la ayuda al pasar el ratón.
  String get resumen => [
    if (texto.isNotEmpty) tr('Texto: {texto}', {'texto': texto}),
    switch (ambito) {
      AmbitoBusqueda.todo => tr('Dónde: todo el catálogo'),
      AmbitoBusqueda.unidad => tr('Dónde: la unidad «{unidad}»', {'unidad': unidad}),
      AmbitoBusqueda.carpeta => tr('Dónde: dentro de la carpeta abierta'),
    },
    if (que == 1) tr('Solo archivos'),
    if (que == 2) tr('Solo carpetas'),
    if (categorias.isNotEmpty) tr('Categorías: {x}', {'x': categorias.map(tr).join(', ')}),
    if (extensiones.trim().isNotEmpty) tr('Extensiones: {x}', {'x': extensiones.trim()}),
    if (tamanoMin.trim().isNotEmpty)
      tr('Desde {x} {unidadTamano}', {'x': tamanoMin.trim(), 'unidadTamano': unidadTamano}),
    if (tamanoMax.trim().isNotEmpty)
      tr('Hasta {x} {unidadTamano}', {'x': tamanoMax.trim(), 'unidadTamano': unidadTamano}),
    if (etiquetas.isNotEmpty) tr('Etiquetas: {x}', {'x': etiquetas.join(', ')}),
    if (valoracionMin > 0)
      tr('Valoración: {valoracionMin} {x} o más', {
        'valoracionMin': valoracionMin,
        'x': valoracionMin == 1 ? tr('estrella') : tr('estrellas'),
      }),
  ].join('\n');
}

/// Posición de la búsqueda con ese nombre (sin distinguir mayúsculas), o -1.
int indiceBusqueda(List<BusquedaGuardada> lista, String nombre) {
  final n = nombre.trim().toLowerCase();
  return lista.indexWhere((b) => b.nombre.toLowerCase() == n);
}

/// Añade [b] al final o, si ya hay una con el mismo nombre, la reemplaza en su sitio.
List<BusquedaGuardada> conBusqueda(List<BusquedaGuardada> lista, BusquedaGuardada b) {
  final i = indiceBusqueda(lista, b.nombre);
  return i < 0 ? [...lista, b] : ([...lista]..[i] = b);
}
