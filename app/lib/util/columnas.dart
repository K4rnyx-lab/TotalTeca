// TotalTeca 2026 – columnas de la lista de archivos (al estilo Easy CD-DA): cuáles hay,
// su ancho inicial y a qué grupo pertenecen en el menú para mostrarlas u ocultarlas.
import 'orden_arbol.dart';

class ColumnaArchivos {
  const ColumnaArchivos(this.id, this.titulo, this.grupo, {this.ancho = 130, this.derecha = false, this.pendiente});
  final String id, titulo, grupo;
  final double ancho;

  /// Texto alineado a la derecha (números).
  final bool derecha;

  /// Si aún no tiene datos: cuándo los tendrá (se dice en el menú).
  final String? pendiente;
}

const columnasDisponibles = <ColumnaArchivos>[
  ColumnaArchivos('nombre', 'Nombre', 'Básicas', ancho: 280),
  ColumnaArchivos('ext', 'Extensión', 'Básicas', ancho: 80),
  ColumnaArchivos('tipo', 'Tipo', 'Básicas', ancho: 160),
  ColumnaArchivos('tamano', 'Tamaño', 'Básicas', ancho: 100, derecha: true),
  ColumnaArchivos('fecha', 'Fecha de modificación', 'Básicas', ancho: 150),
  ColumnaArchivos('atributos', 'Atributos', 'Básicas', ancho: 80),
  ColumnaArchivos('carpeta', 'Carpeta', 'Ubicación', ancho: 220),
  ColumnaArchivos('unidad', 'Unidad', 'Ubicación', ancho: 150),
  ColumnaArchivos('grupo', 'Grupo', 'Ubicación', ancho: 150),
  ColumnaArchivos('duracion', 'Duración', 'Multimedia', ancho: 80, derecha: true),
  ColumnaArchivos('titulo', 'Título', 'Multimedia', ancho: 160),
  ColumnaArchivos('artista', 'Artista', 'Multimedia', ancho: 160),
  ColumnaArchivos('album', 'Álbum', 'Multimedia', ancho: 160),
  ColumnaArchivos('anio', 'Año', 'Multimedia', ancho: 60, derecha: true),
  ColumnaArchivos('genero', 'Género', 'Multimedia', ancho: 110),
  ColumnaArchivos('resolucion', 'Resolución', 'Multimedia', ancho: 100, derecha: true),
  ColumnaArchivos('video', 'Códec de vídeo', 'Multimedia', ancho: 110),
  ColumnaArchivos('audio', 'Códec de audio', 'Multimedia', ancho: 110),
  ColumnaArchivos('bitrate', 'Bitrate', 'Multimedia', ancho: 90, derecha: true),
  ColumnaArchivos('frecuencia', 'Frecuencia', 'Multimedia', ancho: 90, derecha: true),
  ColumnaArchivos('canales', 'Canales', 'Multimedia', ancho: 80),
  ColumnaArchivos('anadido', 'Añadido al catálogo', 'Del catálogo', ancho: 150),
  ColumnaArchivos('alias', 'Nombres alternativos', 'Del catálogo', ancho: 180),
  ColumnaArchivos('comentario', 'Comentario', 'Del catálogo', ancho: 200),
  ColumnaArchivos('valoracion', 'Valoración', 'Del catálogo', ancho: 100),
  ColumnaArchivos('etiquetas', 'Etiquetas', 'Del catálogo', ancho: 180),
];

const columnasPorDefecto = ['nombre', 'tamano', 'tipo', 'fecha'];

/// En los CD de audio (y mixtos), las pistas se ven con su título, artista y duración.
const columnasPorDefectoCd = ['nombre', 'titulo', 'artista', 'duracion', 'tamano'];

ColumnaArchivos? columnaArchivos(String id) {
  for (final c in columnasDisponibles) {
    if (c.id == id) return c;
  }
  return null;
}

/// «RHSA» como en las propiedades de Windows (solo lectura, oculto, sistema, archivo).
String atributosLegibles(int a) =>
    [if (a & 1 != 0) 'R', if (a & 2 != 0) 'H', if (a & 4 != 0) 'S', if (a & 32 != 0) 'A'].join();

/// Columnas de la lista de un grupo (sus subgrupos y unidades). En las filas de grupos solo se
/// rellenan Nombre, Usado, Tipo, Fecha y Archivos.
const columnasUnidadesDisponibles = <ColumnaArchivos>[
  ColumnaArchivos('nombre', 'Nombre', 'Básicas', ancho: 340),
  ColumnaArchivos('tamano', 'Usado', 'Básicas', ancho: 100, derecha: true),
  ColumnaArchivos('tipo', 'Tipo', 'Básicas', ancho: 220),
  ColumnaArchivos('fecha', 'Catalogada / cambio', 'Básicas', ancho: 170),
  ColumnaArchivos('archivos', 'Archivos', 'Básicas', ancho: 90, derecha: true),
  ColumnaArchivos('carpetas', 'Carpetas', 'Básicas', ancho: 90, derecha: true),
  ColumnaArchivos('capacidad', 'Capacidad', 'Disco', ancho: 100, derecha: true),
  ColumnaArchivos('libre', 'Libre', 'Disco', ancho: 100, derecha: true),
  ColumnaArchivos('etiqueta', 'Etiqueta del volumen', 'Disco', ancho: 150),
  ColumnaArchivos('serie', 'Número de serie', 'Disco', ancho: 120),
  ColumnaArchivos('sistema', 'Sistema de archivos', 'Disco', ancho: 120),
  ColumnaArchivos('codigo_barras', 'Código de barras', 'Disco', ancho: 130),
  ColumnaArchivos('valoracion', 'Valoración', 'Del catálogo', ancho: 100),
  ColumnaArchivos('etiquetas', 'Etiquetas', 'Del catálogo', ancho: 180),
  ColumnaArchivos('ubicacion', 'Ubicación', 'Del catálogo', ancho: 150),
  ColumnaArchivos('codigo', 'Código', 'Del catálogo', ancho: 100),
  ColumnaArchivos('precio', 'Precio', 'Del catálogo', ancho: 90, derecha: true),
  ColumnaArchivos('notas', 'Notas', 'Del catálogo', ancho: 200),
];

const columnasUnidadesPorDefecto = ['nombre', 'tamano', 'tipo', 'fecha'];

ColumnaArchivos? columnaUnidades(String id) {
  for (final c in columnasUnidadesDisponibles) {
    if (c.id == id) return c;
  }
  return null;
}

/// Columna del árbol del catálogo (además de «Nombre», que siempre está).
class ColumnaArbol {
  const ColumnaArbol(this.id, this.titulo, {this.orden, this.derecha = false});
  final String id, titulo;

  /// Orden del árbol que se elige con un clic en el título (null = ninguno).
  final OrdenArbol? orden;
  final bool derecha;
}

const columnasArbolDisponibles = [
  ColumnaArbol('tamano', 'Tamaño', orden: OrdenArbol.tamano, derecha: true),
  ColumnaArbol('unidades', 'Unidades', derecha: true),
  ColumnaArbol('fecha', 'Fecha', orden: OrdenArbol.fecha),
  ColumnaArbol('tipo', 'Tipo de soporte', orden: OrdenArbol.tipo),
];

const columnasArbolPorDefecto = ['tamano', 'unidades'];

ColumnaArbol? columnaArbol(String id) {
  for (final c in columnasArbolDisponibles) {
    if (c.id == id) return c;
  }
  return null;
}
