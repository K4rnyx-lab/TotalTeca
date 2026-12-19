// TotalTeca 2026 – columnas de la lista de archivos (al estilo Easy CD-DA): cuáles hay,
// su ancho inicial y a qué grupo pertenecen en el menú para mostrarlas u ocultarlas.
import 'orden_arbol.dart';
import '../idioma/idioma.dart';

class ColumnaArchivos {
  const ColumnaArchivos(this.id, this.titulo, this.grupo, {this.ancho = 130, this.derecha = false, this.pendiente});
  final String id, titulo, grupo;
  final double ancho;

  /// Texto alineado a la derecha (números).
  final bool derecha;

  /// Si aún no tiene datos: cuándo los tendrá (se dice en el menú).
  final String? pendiente;
}

final _columnasDisponiblesPorIdioma = PorIdioma<List<ColumnaArchivos>>(
  () => <ColumnaArchivos>[
    ColumnaArchivos('nombre', tr('Nombre'), tr('Básicas'), ancho: 280),
    ColumnaArchivos('ext', tr('Extensión'), tr('Básicas'), ancho: 80),
    ColumnaArchivos('tipo', tr('Tipo'), tr('Básicas'), ancho: 160),
    ColumnaArchivos('tamano', tr('Tamaño'), tr('Básicas'), ancho: 100, derecha: true),
    ColumnaArchivos('fecha', tr('Fecha de modificación'), tr('Básicas'), ancho: 150),
    ColumnaArchivos('atributos', tr('Atributos'), tr('Básicas'), ancho: 80),
    ColumnaArchivos('carpeta', tr('Carpeta'), tr('Ubicación'), ancho: 220),
    ColumnaArchivos('unidad', tr('Unidad'), tr('Ubicación'), ancho: 150),
    ColumnaArchivos('grupo', tr('Grupo'), tr('Ubicación'), ancho: 150),
    ColumnaArchivos('duracion', tr('Duración'), tr('Multimedia'), ancho: 80, derecha: true),
    ColumnaArchivos('titulo', tr('Título'), tr('Multimedia'), ancho: 160),
    ColumnaArchivos('artista', tr('Artista'), tr('Multimedia'), ancho: 160),
    ColumnaArchivos('album', tr('Álbum'), tr('Multimedia'), ancho: 160),
    ColumnaArchivos('anio', tr('Año'), tr('Multimedia'), ancho: 60, derecha: true),
    ColumnaArchivos('genero', tr('Género'), tr('Multimedia'), ancho: 110),
    ColumnaArchivos('resolucion', tr('Resolución'), tr('Multimedia'), ancho: 100, derecha: true),
    ColumnaArchivos('video', tr('Códec de vídeo'), tr('Multimedia'), ancho: 110),
    ColumnaArchivos('audio', tr('Códec de audio'), tr('Multimedia'), ancho: 110),
    ColumnaArchivos('bitrate', tr('Bitrate'), tr('Multimedia'), ancho: 90, derecha: true),
    ColumnaArchivos('frecuencia', tr('Frecuencia'), tr('Multimedia'), ancho: 90, derecha: true),
    ColumnaArchivos('canales', tr('Canales'), tr('Multimedia'), ancho: 80),
    ColumnaArchivos('anadido', tr('Añadido al catálogo'), tr('Del catálogo'), ancho: 150),
    ColumnaArchivos('alias', tr('Nombres alternativos'), tr('Del catálogo'), ancho: 180),
    ColumnaArchivos('comentario', tr('Comentario'), tr('Del catálogo'), ancho: 200),
    ColumnaArchivos('valoracion', tr('Valoración'), tr('Del catálogo'), ancho: 100),
    ColumnaArchivos('etiquetas', tr('Etiquetas'), tr('Del catálogo'), ancho: 180),
  ],
);

List<ColumnaArchivos> get columnasDisponibles => _columnasDisponiblesPorIdioma.valor;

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
final _columnasUnidadesDisponiblesPorIdioma = PorIdioma<List<ColumnaArchivos>>(
  () => <ColumnaArchivos>[
    ColumnaArchivos('nombre', tr('Nombre'), tr('Básicas'), ancho: 340),
    ColumnaArchivos('tamano', tr('Usado'), tr('Básicas'), ancho: 100, derecha: true),
    ColumnaArchivos('tipo', tr('Tipo'), tr('Básicas'), ancho: 220),
    ColumnaArchivos('fecha', tr('Catalogada / cambio'), tr('Básicas'), ancho: 170),
    ColumnaArchivos('archivos', tr('Archivos'), tr('Básicas'), ancho: 90, derecha: true),
    ColumnaArchivos('carpetas', tr('Carpetas'), tr('Básicas'), ancho: 90, derecha: true),
    ColumnaArchivos('capacidad', tr('Capacidad'), tr('Disco'), ancho: 100, derecha: true),
    ColumnaArchivos('libre', tr('Libre'), tr('Disco'), ancho: 100, derecha: true),
    ColumnaArchivos('etiqueta', tr('Etiqueta del volumen'), tr('Disco'), ancho: 150),
    ColumnaArchivos('serie', tr('Número de serie'), tr('Disco'), ancho: 120),
    ColumnaArchivos('sistema', tr('Sistema de archivos'), tr('Disco'), ancho: 120),
    ColumnaArchivos('codigo_barras', tr('Código de barras'), tr('Disco'), ancho: 130),
    ColumnaArchivos('valoracion', tr('Valoración'), tr('Del catálogo'), ancho: 100),
    ColumnaArchivos('etiquetas', tr('Etiquetas'), tr('Del catálogo'), ancho: 180),
    ColumnaArchivos('ubicacion', tr('Ubicación'), tr('Del catálogo'), ancho: 150),
    ColumnaArchivos('codigo', tr('Código'), tr('Del catálogo'), ancho: 100),
    ColumnaArchivos('precio', tr('Precio'), tr('Del catálogo'), ancho: 90, derecha: true),
    ColumnaArchivos('notas', tr('Notas'), tr('Del catálogo'), ancho: 200),
  ],
);
List<ColumnaArchivos> get columnasUnidadesDisponibles => _columnasUnidadesDisponiblesPorIdioma.valor;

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

final _columnasArbolDisponiblesPorIdioma = PorIdioma<List<ColumnaArbol>>(
  () => [
    ColumnaArbol('tamano', tr('Tamaño'), orden: OrdenArbol.tamano, derecha: true),
    ColumnaArbol('unidades', tr('Unidades'), derecha: true),
    ColumnaArbol('fecha', tr('Fecha'), orden: OrdenArbol.fecha),
    ColumnaArbol('tipo', tr('Tipo de soporte'), orden: OrdenArbol.tipo),
  ],
);

List<ColumnaArbol> get columnasArbolDisponibles => _columnasArbolDisponiblesPorIdioma.valor;

const columnasArbolPorDefecto = ['tamano', 'unidades'];

ColumnaArbol? columnaArbol(String id) {
  for (final c in columnasArbolDisponibles) {
    if (c.id == id) return c;
  }
  return null;
}
