// TotalTeca 2026 – menús del botón derecho (grupos, unidades, carpetas y archivos)
// y las órdenes de cambiar nombre, mover y eliminar, siempre con confirmación.
// Todo esto cambia solo el catálogo: nunca toca los archivos de los discos.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:totalteca/pantallas/dialogo_movible.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../estado.dart';
import '../nucleo/modelos.dart';
import '../util/formato.dart';
import '../util/tactil.dart';
import '../util/papelera.dart';
import 'acciones.dart';
import 'comparar.dart';
import 'prestamos.dart';
import 'catalogo_vista.dart' show subirNivel;
import 'destino.dart';
import 'juntar.dart';
import 'unir.dart';
import 'marcas.dart';
import 'portapapeles.dart';
import 'propiedades.dart';
import 'emoji.dart';
import 'iconos.dart' show esObjetoFisico;
import 'colecciones.dart';
import 'rapida.dart';
import 'anadir_articulo.dart';
import 'disco_musicbrainz.dart';
import 'comparar_carpeta_mb.dart'
    show carpetaConAudio, carpetaConVideo, carpetaConLibros, carpetaConJuegos, buscarDiscoDeCarpeta;
import 'buscar_con_fotos.dart' show buscarConFotos;
import 'juego.dart' show buscarJuego, carpetaArcade, esJuegoComprimido;
import 'libro.dart' show buscarLibro, esExtensionLibro;
import '../util/juegos.dart' show esExtensionJuego;
import 'pelicula_tmdb.dart';
import 'reparar_nombres.dart';
import '../util/carpeta_mb.dart' show esExtensionVideo;
import '../idioma/idioma.dart';

// --- menús ----------------------------------------------------------------------

PopupMenuItem<VoidCallback> _opcion(
  IconData icono,
  String texto,
  VoidCallback? f, {
  String? atajo,
  bool peligro = false,
}) => PopupMenuItem<VoidCallback>(
  value: f,
  enabled: f != null,
  // Con el dedo (Android), filas más altas.
  height: Platform.isAndroid ? 44 : 30,
  child: Builder(
    builder: (context) {
      final cs = Theme.of(context).colorScheme;
      final color = peligro ? cs.error : null;
      return Row(
        children: [
          Icono(icono, size: 18, color: color),
          SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: TextStyle(color: color)),
          ),
          // Los atajos de teclado no sirven con el dedo.
          if (atajo != null && !esTactil(context)) ...[
            SizedBox(width: 24),
            Text(atajo, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          ],
        ],
      );
    },
  ),
);

/// Hay un menú del botón derecho abierto: mientras tanto no se abre otro encima (en Windows, un
/// segundo clic con el botón derecho llegaba a abrir otro menú sobre el primero).
bool _hayMenuAbierto = false;

/// Como showMenu, pero nunca abre un menú si ya hay otro abierto.
Future<T?> menuUnico<T>({
  required BuildContext context,
  required RelativeRect position,
  required List<PopupMenuEntry<T>> items,
  BoxConstraints? constraints,
}) async {
  if (_hayMenuAbierto) return null;
  _hayMenuAbierto = true;
  try {
    // En el móvil, el menú sale desde abajo, con filas para el dedo (diseño aprobado el 20/12/2026).
    if (formaPantalla(context) == Forma.movil) return await menuDesdeAbajo<T>(context, items);
    // Más ancho que el de siempre (280) para que «Eliminar unidad del catálogo…» quepa en una línea; si no
    // cabe en alto, el menú se desplaza.
    return await showMenu<T>(
      context: context,
      position: position,
      items: items,
      constraints: constraints ?? BoxConstraints(minWidth: 112, maxWidth: 400),
    );
  } finally {
    _hayMenuAbierto = false;
  }
}

/// Un menú (las mismas opciones que el del botón derecho) como hoja desde abajo, con desplazamiento si no cabe.
Future<T?> menuDesdeAbajo<T>(BuildContext context, List<PopupMenuEntry<T>> items) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      // Las opciones son de menú (PopupMenuItem): para la accesibilidad, la hoja hace de menú.
      child: Semantics(
        role: SemanticsRole.menu,
        explicitChildNodes: true,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
      ),
    ),
  ),
);

Future<void> _mostrar(BuildContext context, Offset pos, List<PopupMenuEntry<VoidCallback>> items) async {
  final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
  final f = await menuUnico<VoidCallback>(
    context: context,
    position: RelativeRect.fromRect(pos & Size(1, 1), Offset.zero & caja.size),
    items: items,
  );
  f?.call();
}

/// Menú de un elemento del árbol (catálogo, grupo, «Sin grupo», unidad o carpeta).
Future<void> menuNodo(BuildContext context, EstadoApp e, Nodo n, Offset pos) async {
  final libre = e.tarea == null;
  VoidCallback? si(bool ok, VoidCallback f) => ok && libre ? f : null;
  final items = <PopupMenuEntry<VoidCallback>>[];
  switch (n) {
    // La sesión rápida y las consultas no tienen archivo propio: no se cambian de nombre, no se guardan ni se
    // eliminan (Supr las cierra).
    case NodoRaiz() when e.sesion.rapida:
      items.addAll([
        _opcion(iconoRapida, tr('Consultar más…'), si(true, () => consultaRapida(context, e))),
        _opcion(Icons.photo_camera_outlined, tr('Buscar con fotos…'), si(true, () => buscarConFotos(context, e))),
        _opcion(
          Icons.travel_explore,
          tr('Buscar un disco en MusicBrainz…'),
          si(true, () => anadirDiscoMusicBrainz(context, e)),
        ),
        _opcion(
          Icons.local_movies_outlined,
          tr('Buscar una película en TMDb…'),
          si(true, () => buscarPeliculaTmdb(context, e)),
        ),
        _opcion(
          Icons.menu_book_outlined,
          tr('Buscar un libro o una revista…'),
          si(true, () => buscarLibro(context, e)),
        ),
        _opcion(Icons.sports_esports_outlined, tr('Buscar un juego…'), si(true, () => buscarJuego(context, e))),
        _opcion(
          Icons.create_new_folder_outlined,
          tr('Nuevo grupo…'),
          si(true, () {
            e.seleccionar(NodoRaiz());
            nuevoGrupo(context, e);
          }),
          atajo: 'Ctrl+G',
        ),
        _opcion(Icons.file_copy_outlined, tr('Buscar duplicados…'), si(true, () => e.verDuplicados(unidades: []))),
        _opcion(Icons.bar_chart, tr('Estadísticas…'), si(true, () => e.cambiarModulo(Modulo.estadisticas))),
        PopupMenuDivider(height: 7),
        ..._opcionesPortapapeles(context, e, n, libre),
        _opcion(Icons.drive_file_move_outline, tr('Pasar a un catálogo…'), si(true, () => pasarACatalogo(context, e))),
        _opcion(
          Icons.close,
          e.sesion.esConsulta ? tr('Cerrar la consulta') : tr('Cerrar la sesión rápida'),
          si(true, () => cerrarRapida(context, e)),
        ),
      ]);
    case NodoRaiz():
      items.addAll([
        _opcion(
          Icons.create_new_folder_outlined,
          tr('Nuevo grupo…'),
          si(true, () {
            e.seleccionar(NodoRaiz());
            nuevoGrupo(context, e);
          }),
          atajo: 'Ctrl+G',
        ),
        _opcion(
          Icons.add_to_drive_outlined,
          tr('Añadir unidad…'),
          si(true, () => anadirUnidad(context, e)),
          atajo: 'Ctrl+D',
        ),
        _opcion(
          Icons.library_add_outlined,
          tr('Añadir disco, película, libro o juego…'),
          si(true, () => anadirArticulo(context, e)),
        ),
        _opcion(Icons.file_copy_outlined, tr('Buscar duplicados…'), si(true, () => e.verDuplicados(unidades: []))),
        _opcion(Icons.bar_chart, tr('Estadísticas…'), si(true, () => e.cambiarModulo(Modulo.estadisticas))),
        _opcion(
          Icons.auto_fix_high,
          tr('Reparar nombres mal leídos…'),
          si(true, () => repararNombresMalLeidos(context, e)),
        ),
        PopupMenuDivider(height: 7),
        ..._opcionesPortapapeles(context, e, n, libre),
        _opcion(
          Icons.edit_outlined,
          tr('Cambiar nombre del catálogo…'),
          si(true, () => renombrarArchivoCatalogo(context, e)),
          atajo: 'F2',
        ),
        _opcion(
          Icons.event_available_outlined,
          tr('Guardar como copia con fecha…'),
          si(true, () => guardarCopiaConFecha(context, e)),
        ),
        _opcion(Icons.merge_type, tr('Unir catálogos…'), si(e.sesiones.length > 1, () => unirCatalogos(context, e))),
        _opcion(
          Icons.library_add_check_outlined,
          tr('Guardar los catálogos abiertos como colección…'),
          si(true, () => guardarColeccion(context, e)),
        ),
        _opcion(Icons.close, tr('Cerrar catálogo'), si(true, () => cerrarCatalogo(context, e))),
        PopupMenuDivider(height: 7),
        _opcion(
          Icons.delete_forever_outlined,
          tr('Eliminar el archivo del catálogo…'),
          si(true, () => eliminarArchivoCatalogo(context, e)),
          atajo: tr('Supr'),
          peligro: true,
        ),
      ]);
    case NodoSinGrupo():
      final hay = e.unidadesSinGrupo().isNotEmpty;
      items.addAll([
        _opcion(
          Icons.add_to_drive_outlined,
          tr('Añadir unidad…'),
          si(true, () {
            e.seleccionar(NodoSinGrupo());
            anadirUnidad(context, e);
          }),
        ),
        PopupMenuDivider(height: 7),
        ..._opcionesPortapapeles(context, e, n, libre),
        _opcion(Icons.drive_file_move_outline, tr('Mover todas a un grupo…'), si(hay, () => moverSinGrupo(context, e))),
        _opcion(
          Icons.move_up_outlined,
          tr('Copiar o mover todas a otro catálogo…'),
          si(hay, () => copiarOMoverVarias(context, e, e.unidadesSinGrupo(), que: tr('las unidades de «Sin grupo»'))),
        ),
        PopupMenuDivider(height: 7),
        _opcion(
          Icons.delete_outline,
          tr('Eliminar todas del catálogo…'),
          si(hay, () => eliminarNodo(context, e, n)),
          atajo: tr('Supr'),
          peligro: true,
        ),
      ]);
    case NodoGrupo(:final id):
      final g = e.grupo(id);
      if (g == null) return;
      items.addAll([
        _opcion(
          Icons.create_new_folder_outlined,
          tr('Nuevo grupo dentro…'),
          si(true, () {
            e.seleccionar(n);
            nuevoGrupo(context, e);
          }),
        ),
        _opcion(
          Icons.add_to_drive_outlined,
          tr('Añadir unidad a este grupo…'),
          si(true, () {
            e.seleccionar(n);
            anadirUnidad(context, e);
          }),
        ),
        _opcion(
          Icons.library_add_outlined,
          tr('Añadir disco, película, libro o juego a este grupo…'),
          si(true, () => anadirArticulo(context, e, grupo: id)),
        ),
        _opcion(
          Icons.file_copy_outlined,
          tr('Buscar duplicados en este grupo…'),
          si(
            e.unidadesDeGrupo(id, conSubgrupos: true).isNotEmpty,
            () => e.verDuplicados(unidades: [for (final u in e.unidadesDeGrupo(id, conSubgrupos: true)) u.id]),
          ),
        ),
        PopupMenuDivider(height: 7),
        ..._opcionesPortapapeles(context, e, n, libre),
        _opcion(Icons.edit_outlined, tr('Cambiar nombre…'), si(true, () => renombrarNodo(context, e, n)), atajo: 'F2'),
        _opcion(Icons.drive_file_move_outline, tr('Mover a otro grupo…'), si(true, () => moverGrupo(context, e, g))),
        _opcion(
          Icons.move_up_outlined,
          tr('Copiar o mover a otro catálogo o grupo…'),
          si(
            true,
            () => copiarOMoverVarias(
              context,
              e,
              e.unidadesDeGrupo(id, conSubgrupos: true),
              que: tr('el grupo «{nombre}»', {'nombre': g.nombre}),
              grupo: g,
            ),
          ),
        ),
        PopupMenuDivider(height: 7),
        _opcion(
          Icons.delete_outline,
          tr('Eliminar grupo…'),
          si(true, () => eliminarNodo(context, e, n)),
          atajo: tr('Supr'),
          peligro: true,
        ),
      ]);
    case NodoUnidad(:final id):
      final u = e.unidad(id);
      if (u == null) return;
      // Juego o libro en papel: no hay nada que leer, actualizar, comparar ni juntar.
      final objeto = esObjetoFisico(u);
      items.addAll([
        if (!objeto) ...[
          _opcion(
            Icons.sync,
            tr('Actualizar unidad…'),
            si(true, () {
              e.seleccionar(n);
              actualizarUnidad(context, e);
            }),
            atajo: 'F5',
          ),
          _opcion(
            Icons.compare_arrows,
            tr('Comparar con lo catalogado…'),
            si(true, () {
              e.seleccionar(n);
              compararUnidad(context, e, unidad: u);
            }),
          ),
        ],
        if (u.tipoSoporte == 5 || u.tipoSoporte == 6)
          _opcion(
            Icons.album_outlined,
            tr('Datos del disco en MusicBrainz…'),
            si(true, () => datosDiscoCatalogado(context, e, u)),
          ),
        if (u.discoVideo == 'dvd' || u.discoVideo == 'bluray')
          _opcion(
            Icons.local_movies_outlined,
            tr('Datos de la película en TMDb…'),
            si(true, () => buscarPeliculaTmdb(context, e, unidad: u)),
          ),
        PopupMenuDivider(height: 7),
        ..._opcionesPrestamo(context, e, u, pos, libre),
        PopupMenuDivider(height: 7),
        ..._opcionesPortapapeles(context, e, n, libre),
        _opcion(Icons.edit_outlined, tr('Cambiar nombre…'), si(true, () => renombrarNodo(context, e, n)), atajo: 'F2'),
        _opcion(Icons.drive_file_move_outline, tr('Mover a otro grupo…'), si(true, () => moverUnidad(context, e, u))),
        if (!objeto)
          _opcion(Icons.merge_type, tr('Juntar con otra unidad…'), si(true, () => juntarConOtra(context, e, u))),
        _opcion(
          Icons.copy_all_outlined,
          tr('Copiar a otro catálogo o grupo…'),
          si(true, () => copiarOMover(context, e, u, mover: false)),
        ),
        _opcion(
          Icons.move_up_outlined,
          tr('Mover a otro catálogo o grupo…'),
          si(true, () => copiarOMover(context, e, u, mover: true)),
        ),
        ...opcionesMarcas(context, e, 'u$id', pos, libre: libre),
        PopupMenuDivider(height: 7),
        _opcion(
          Icons.delete_outline,
          tr('Eliminar unidad del catálogo…'),
          si(true, () => eliminarNodo(context, e, n)),
          atajo: tr('Supr'),
          peligro: true,
        ),
      ]);
    case NodoCarpeta(:final carpeta):
      items.addAll(_opcionesEntrada(context, e, carpeta, libre, enArbol: true, pos: pos));
  }
  if (n is! NodoCarpeta) items.addAll(_opcionesInforme(e, n.clave));
  if (n is! NodoCarpeta) {
    items.addAll([
      PopupMenuDivider(height: 7),
      _opcion(
        Icons.info_outline,
        tr('Propiedades'),
        () => mostrarPropiedadesNodo(context, e, n),
        atajo: tr('Alt+Intro'),
      ),
    ]);
  }
  await _mostrar(context, pos, items);
}

/// «Prestar…» o «Devolver», y «Ubicación ▸», de una unidad.
List<PopupMenuEntry<VoidCallback>> _opcionesPrestamo(
  BuildContext context,
  EstadoApp e,
  Unidad u,
  Offset pos,
  bool libre,
) {
  Prestamo? prestada;
  try {
    if (libre) prestada = e.catalogo?.prestamoActivo(u.id);
  } catch (_) {}
  return [
    if (prestada == null)
      _opcion(Icons.handshake_outlined, tr('Prestar…'), libre ? () => prestarUnidad(context, e, unidad: u) : null)
    else
      _opcion(
        Icons.assignment_return_outlined,
        prestada.meLoPrestaron
            ? tr('Devolver (me la prestó {nombrePersona})…', {'nombrePersona': prestada.nombrePersona})
            : tr('Devolver (prestada a {nombrePersona})…', {'nombrePersona': prestada.nombrePersona}),
        libre ? () => devolverUnidad(context, e, u) : null,
      ),
    _opcion(
      Icons.place_outlined,
      u.ubicacion.isEmpty ? tr('Ubicación ▸') : tr('Ubicación: {ubicacion} ▸', {'ubicacion': u.ubicacion}),
      libre ? () => menuUbicacion(context, e, u, pos) : null,
    ),
  ];
}

/// Menú de una carpeta o archivo de la lista de contenido o de los resultados de búsqueda.
Future<void> menuEntrada(BuildContext context, EstadoApp e, Entrada x, Offset pos, {bool enBusqueda = false}) =>
    _mostrar(context, pos, _opcionesEntrada(context, e, x, e.tarea == null, enBusqueda: enBusqueda, pos: pos));

List<PopupMenuEntry<VoidCallback>> _opcionesEntrada(
  BuildContext context,
  EstadoApp e,
  Entrada x,
  bool libre, {
  bool enArbol = false,
  bool enBusqueda = false,
  Offset pos = Offset.zero,
}) {
  VoidCallback? si(VoidCallback f) => libre ? f : null;
  return [
    if (enBusqueda)
      _opcion(Icons.open_in_new, tr('Mostrar en el catálogo'), () => irAEntrada(context, e, x))
    else if (x.esCarpeta && !enArbol)
      _opcion(Icons.folder_open_outlined, tr('Abrir'), () => e.irA(x.unidad, x), atajo: tr('Intro')),
    _opcion(Icons.content_copy, tr('Copiar ruta'), () => copiarRuta(context, e, x)),
    if (x.esCarpeta && e.unidad(x.unidad) != null) ...[
      _opcion(
        Icons.copy_all_outlined,
        tr('Copiar carpeta a otro catálogo o grupo…'),
        si(() => copiarOMover(context, e, e.unidad(x.unidad)!, carpeta: x, mover: false)),
      ),
      _opcion(
        Icons.move_up_outlined,
        tr('Mover carpeta a otro catálogo o grupo…'),
        si(() => copiarOMover(context, e, e.unidad(x.unidad)!, carpeta: x, mover: true)),
      ),
    ],
    // Carpeta con audio: buscar su disco en MusicBrainz y compararlo con los archivos; carpeta con vídeos o
    // archivo de vídeo: la película en TMDb (pedido por el usuario el 16/12/2026).
    if (x.esCarpeta && e.catalogo != null && carpetaConAudio(e.catalogo!, x))
      _opcion(
        Icons.album_outlined,
        tr('Buscar el disco en MusicBrainz…'),
        si(() => buscarDiscoDeCarpeta(context, e, x)),
      ),
    if ((x.esCarpeta && e.catalogo != null && carpetaConVideo(e.catalogo!, x)) ||
        (!x.esCarpeta && esExtensionVideo(x.extension)))
      _opcion(
        Icons.local_movies_outlined,
        tr('Buscar la película en TMDb…'),
        si(() => buscarPeliculaTmdb(context, e, entrada: x)),
      ),
    // Libros electrónicos y cómics: el libro por el nombre (o el ISBN que lleve).
    if ((x.esCarpeta && e.catalogo != null && carpetaConLibros(e.catalogo!, x)) ||
        (!x.esCarpeta && esExtensionLibro(x.extension)))
      _opcion(Icons.menu_book_outlined, tr('Buscar el libro…'), si(() => buscarLibro(context, e, entrada: x))),
    // ROM e imágenes de juegos: el juego por el nombre (sin las marcas de No-Intro y Redump).
    if ((x.esCarpeta && e.catalogo != null && (carpetaConJuegos(e.catalogo!, x) || carpetaArcade(e.catalogo!, x))) ||
        (!x.esCarpeta && esExtensionJuego(x.extension)) ||
        (e.catalogo != null && esJuegoComprimido(e.catalogo!, x)))
      _opcion(Icons.sports_esports_outlined, tr('Buscar el juego…'), si(() => buscarJuego(context, e, entrada: x))),
    ..._opcionesInforme(e, enArbol ? 'c${x.id}' : EstadoApp.claveEntrada(x), enBusqueda: enBusqueda),
    PopupMenuDivider(height: 7),
    if (x.esCarpeta && !enBusqueda) ..._opcionesPortapapeles(context, e, NodoCarpeta(x), libre),
    _opcion(Icons.edit_outlined, tr('Cambiar nombre…'), si(() => renombrarEntrada(context, e, x)), atajo: 'F2'),
    _opcion(
      Icons.notes_outlined,
      tr('Comentario y nombres alternativos…'),
      si(() => editarNotasEntrada(context, e, x)),
    ),
    ...opcionesMarcas(
      context,
      e,
      enArbol ? 'c${x.id}' : EstadoApp.claveEntrada(x),
      pos,
      libre: libre,
      conMarcados: !enBusqueda,
    ),
    PopupMenuDivider(height: 7),
    _opcion(
      Icons.delete_outline,
      x.esCarpeta ? tr('Eliminar carpeta del catálogo…') : tr('Eliminar archivo del catálogo…'),
      si(() => eliminarEntrada(context, e, x)),
      atajo: tr('Supr'),
      peligro: true,
    ),
    PopupMenuDivider(height: 7),
    _opcion(
      Icons.info_outline,
      tr('Propiedades'),
      () => mostrarPropiedadesEntrada(context, e, x),
      atajo: tr('Alt+Intro'),
    ),
  ];
}

/// Copiar, cortar y pegar (Ctrl+C, Ctrl+X, Ctrl+V) en los menús del árbol y de las carpetas.
List<PopupMenuEntry<VoidCallback>> _opcionesPortapapeles(BuildContext context, EstadoApp e, Nodo n, bool libre) {
  final copiable = n is NodoGrupo || n is NodoUnidad || n is NodoCarpeta;
  final pp = portapapeles;
  // Va justo antes de «Cambiar nombre» (como en el Explorador), con una raya debajo.
  return [
    if (copiable) ...[
      _opcion(
        Icons.content_copy_outlined,
        tr('Copiar'),
        libre ? () => copiarElegido(context, e, nodo: n) : null,
        atajo: 'Ctrl+C',
      ),
      _opcion(
        Icons.content_cut,
        tr('Cortar'),
        libre ? () => copiarElegido(context, e, nodo: n, cortar: true) : null,
        atajo: 'Ctrl+X',
      ),
    ],
    if (n is! NodoCarpeta)
      _opcion(
        Icons.content_paste,
        pp == null
            ? tr('Pegar')
            : tr('Pegar «{texto}»{x}', {'texto': pp.que.texto, 'x': pp.cortar ? ' (cortado)' : ''}),
        libre && pp != null ? () => pegar(context, e, en: n) : null,
        atajo: 'Ctrl+V',
      ),
    PopupMenuDivider(height: 7),
  ];
}

/// «Marcar para informe» y «Crear informe de lo seleccionado» en los menús del botón derecho.
List<PopupMenuEntry<VoidCallback>> _opcionesInforme(EstadoApp e, String clave, {bool enBusqueda = false}) {
  if (enBusqueda) return [];
  final marcado = e.marcados.contains(clave);
  final n = e.marcados.length + (marcado ? 0 : 1);
  return [
    PopupMenuDivider(height: 7),
    _opcion(
      marcado ? Icons.check_box_outlined : Icons.check_box_outline_blank,
      marcado ? tr('Quitar la marca') : tr('Marcar para informe'),
      () => e.alternarMarca(clave),
      atajo: tr('Ctrl+clic'),
    ),
    _opcion(
      Icons.summarize_outlined,
      e.marcados.isEmpty || (e.marcados.length == 1 && marcado)
          ? tr('Crear informe de esto…')
          : tr('Crear informe de lo seleccionado ({n})…', {'n': n}),
      e.tarea == null ? () => e.pedirInformeSeleccion([clave]) : null,
    ),
  ];
}

// --- órdenes -------------------------------------------------------------------

/// Ir a la carpeta (o a la carpeta que contiene el archivo) en el catálogo.
Future<void> irAEntrada(BuildContext context, EstadoApp e, Entrada x) async {
  try {
    if (x.esCarpeta) {
      e.irA(x.unidad, x);
    } else {
      e.irA(x.unidad, x.padre == null ? null : e.catalogo!.entrada(x.padre!), marcar: x);
    }
    e.cambiarModulo(Modulo.catalogo);
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
  }
}

void copiarRuta(BuildContext context, EstadoApp e, Entrada x) {
  final ruta = e.catalogo!.rutaDe(x.id);
  Clipboard.setData(ClipboardData(text: ruta));
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(tr('Ruta copiada: {ruta}', {'ruta': ruta}))));
}

Future<String?> _pedirNombre(BuildContext context, String titulo, String actual) {
  final ctl = TextEditingController(text: actual);
  // Al cambiar el nombre de un archivo, se selecciona sin la extensión, como en Windows.
  final punto = actual.lastIndexOf('.');
  ctl.selection = TextSelection(baseOffset: 0, extentOffset: punto > 0 ? punto : actual.length);
  return mostrarDialogo<String>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(titulo),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(labelText: tr('Nombre nuevo')),
          onSubmitted: (v) => Navigator.pop(d, v),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text), child: Text(tr('Cambiar'))),
      ],
    ),
  );
}

Future<void> _hacer(BuildContext context, Future<void> Function() f) async {
  try {
    await f();
  } catch (err) {
    if (context.mounted) await mostrarError(context, err);
  }
}

Future<void> renombrarNodo(BuildContext context, EstadoApp e, Nodo n) async {
  final c = e.catalogo;
  if (c == null) return;
  switch (n) {
    case NodoGrupo(:final id):
      final g = e.grupo(id);
      if (g == null) return;
      final nombre = await _pedirNombre(context, tr('Cambiar el nombre del grupo'), g.nombre);
      if (nombre == null || nombre.trim() == g.nombre || !context.mounted) return;
      await aplicarNombreNodo(context, e, n, nombre);
    case NodoUnidad(:final id):
      final u = e.unidad(id);
      if (u == null) return;
      final nombre = await _pedirNombre(context, tr('Cambiar el nombre de la unidad'), u.nombre);
      if (nombre == null || nombre.trim() == u.nombre || !context.mounted) return;
      await aplicarNombreNodo(context, e, n, nombre);
    case NodoCarpeta(:final carpeta):
      await renombrarEntrada(context, e, carpeta);
    case NodoRaiz() when e.sesion.rapida:
      break;
    case NodoRaiz():
      await renombrarArchivoCatalogo(context, e);
    case NodoSinGrupo():
      break;
  }
}

Future<void> renombrarEntrada(BuildContext context, EstadoApp e, Entrada x) async {
  final c = e.catalogo;
  if (c == null) return;
  final nombre = await _pedirNombre(
    context,
    x.esCarpeta ? tr('Cambiar el nombre de la carpeta') : tr('Cambiar el nombre del archivo'),
    x.nombre,
  );
  if (nombre == null || nombre.trim() == x.nombre || !context.mounted) return;
  await aplicarNombreEntrada(context, e, x, nombre);
}

/// Nombre actual de lo que se puede renombrar en el árbol (null = no se puede).
String? nombreDeNodo(EstadoApp e, Nodo n) => switch (n) {
  NodoRaiz() => e.catalogo?.nombre,
  NodoGrupo(:final id) => e.grupo(id)?.nombre,
  NodoUnidad(:final id) => e.unidad(id)?.nombre,
  NodoCarpeta(:final carpeta) => carpeta.nombre,
  NodoSinGrupo() => null,
};

/// Pone el nombre nuevo a un grupo, unidad o carpeta del árbol.
Future<void> aplicarNombreNodo(BuildContext context, EstadoApp e, Nodo n, String nombre) async {
  final c = e.catalogo;
  if (c == null) return;
  switch (n) {
    case NodoGrupo(:final id):
      await _hacer(context, () async {
        c.renombrar('grupo', id, nombre);
        e.recargar(conservarCarpeta: true);
      });
    case NodoUnidad(:final id):
      await _hacer(context, () async {
        c.renombrar('unidad', id, nombre);
        e.recargar(conservarCarpeta: true);
      });
    case NodoCarpeta(:final carpeta):
      await aplicarNombreEntrada(context, e, carpeta, nombre);
    case NodoRaiz() when e.sesion.rapida:
      break;
    case NodoRaiz():
      await renombrarArchivoCatalogo(context, e, nombre);
    case NodoSinGrupo():
      break;
  }
}

/// Pone el nombre nuevo a un archivo o carpeta.
Future<void> aplicarNombreEntrada(BuildContext context, EstadoApp e, Entrada x, String nombre) async {
  final c = e.catalogo;
  if (c == null) return;
  await _hacer(context, () async {
    c.renombrar('entrada', x.id, nombre);
    final marcada = e.entradaMarcada?.id == x.id;
    final antes = e.resultados;
    e.recargar(conservarCarpeta: true);
    e.refrescarResultados(antes);
    if (marcada) e.marcar(c.entrada(x.id));
  });
}

/// Elegir un grupo de destino (con «Sin grupo» o «Primer nivel» como primera opción).
Future<(int?,)?> _elegirGrupo(
  BuildContext context,
  EstadoApp e, {
  required String titulo,
  required String ninguno,
  int? actual,
  Set<int> excluir = const {},
}) {
  final filas = <(int, int)>[]; // (id, nivel)
  void anadir(int? padre, int nivel) {
    final hijos = e.gruposHijos(padre)..sort((a, b) => compararNombres(a.nombre, b.nombre));
    for (final g in hijos) {
      if (excluir.contains(g.id)) continue;
      filas.add((g.id, nivel));
      anadir(g.id, nivel + 1);
    }
  }

  anadir(null, 0);
  return mostrarDialogo<(int?,)>(
    context: context,
    builder: (d) {
      final cs = Theme.of(d).colorScheme;
      Widget fila(int? id, String texto, IconData icono, int nivel) => ListTile(
        dense: true,
        selected: id == actual,
        selectedTileColor: cs.secondaryContainer,
        contentPadding: EdgeInsets.only(left: 16.0 + nivel * 20, right: 16),
        leading: Icono(icono, size: 20),
        title: Text(texto),
        trailing: id == actual ? Text(tr('(ahora)')) : null,
        onTap: id == actual ? null : () => Navigator.pop(d, (id,)),
      );
      return AlertDialog(
        title: Text(titulo),
        contentPadding: EdgeInsets.symmetric(vertical: 12),
        content: SizedBox(
          width: 420,
          height: (MediaQuery.sizeOf(context).height - 280).clamp(160.0, 360.0),
          child: ListView(
            children: [
              fila(null, ninguno, Icons.inventory_2_outlined, 0),
              for (final (id, nivel) in filas) fila(id, e.grupo(id)!.nombre, Icons.folder_special_outlined, nivel),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar')))],
      );
    },
  );
}

Future<void> moverUnidad(BuildContext context, EstadoApp e, Unidad u) async {
  final c = e.catalogo;
  if (c == null) return;
  final grupos = [
    for (final g in e.grupos)
      if (g.unidadesDirectas.contains(u.id)) g.id,
  ];
  final r = await _elegirGrupo(
    context,
    e,
    titulo: tr('Mover «{nombre}» a…', {'nombre': u.nombre}),
    ninguno: tr('Sin grupo'),
    actual: grupos.length == 1 ? grupos.first : (grupos.isEmpty ? null : -1),
  );
  if (r == null || !context.mounted) return;
  await _hacer(context, () async {
    await c.agrupar(tr('Mover «{nombre}»', {'nombre': u.nombre}), () => c.moverUnidad(u.id, r.$1));
    e.recargar(conservarCarpeta: true);
    e.desplegarHasta(e.rutaUnidad(u.id));
    e.seleccionar(NodoUnidad(u.id));
  });
}

Future<void> moverGrupo(BuildContext context, EstadoApp e, Grupo g) async {
  final c = e.catalogo;
  if (c == null) return;
  // Ni el propio grupo ni sus subgrupos pueden ser el destino.
  final excluir = <int>{g.id};
  void sub(int id) {
    for (final h in e.gruposHijos(id)) {
      excluir.add(h.id);
      sub(h.id);
    }
  }

  sub(g.id);
  final r = await _elegirGrupo(
    context,
    e,
    titulo: tr('Mover el grupo «{nombre}» dentro de…', {'nombre': g.nombre}),
    ninguno: tr('Primer nivel (fuera de cualquier grupo)'),
    actual: g.padre,
    excluir: excluir,
  );
  if (r == null || !context.mounted) return;
  await _hacer(context, () async {
    await c.agrupar(tr('Mover el grupo «{nombre}»', {'nombre': g.nombre}), () => c.moverGrupo(g.id, r.$1));
    e.recargar(conservarCarpeta: true);
    e.desplegarHasta(e.rutaGrupo(g.id));
    e.seleccionar(NodoGrupo(g.id));
  });
}

/// Cuadro de confirmación para eliminar, con el aviso de que el disco no se toca.
Future<T?> _confirmarEliminar<T>(
  BuildContext context,
  EstadoApp e, {
  required String titulo,
  required List<Widget> contenido,
  required T Function() valor,
  String? boton,
}) {
  boton ??= tr('Eliminar');
  return mostrarDialogo<T>(
    context: context,
    builder: (d) {
      final cs = Theme.of(d).colorScheme;
      final t = Theme.of(d).textTheme;
      return AlertDialog(
        scrollable: true,
        icon: Icono(Icons.delete_outline, color: cs.error),
        title: Text(titulo),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...contenido,
              const SizedBox(height: 16),
              Text(
                tr('Solo se quita del catálogo: los archivos de tus discos no se tocan.'),
                style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Text(
                tr(
                  'El archivo del catálogo no cambia hasta que pulses Guardar: si te equivocas, '
                  'cierra sin guardar.',
                ),
                style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(autofocus: true, onPressed: () => Navigator.pop(d), child: Text(tr('Cancelar'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError),
            onPressed: () => Navigator.pop(d, valor()),
            child: Text(boton!),
          ),
        ],
      );
    },
  );
}

Future<void> eliminarNodo(BuildContext context, EstadoApp e, Nodo n) async {
  final c = e.catalogo;
  if (c == null || e.tarea != null) return;
  switch (n) {
    case NodoGrupo(:final id):
      final g = e.grupo(id);
      if (g == null) return;
      final us = e.unidadesDeGrupo(id, conSubgrupos: true);
      final subgrupos = e.grupos.where((x) => x.padre == id).length;
      var conUnidades = false;
      final ok = await _confirmarEliminar<bool>(
        context,
        e,
        titulo: tr('Eliminar el grupo «{nombre}»', {'nombre': g.nombre}),
        valor: () => conUnidades,
        contenido: [
          if (subgrupos > 0)
            Text(tr('Se eliminan también sus {x}.', {'x': cuenta(subgrupos, 'subgrupo', 'subgrupos')})),
          if (us.isEmpty)
            Text(tr('El grupo está vacío.'))
          else
            StatefulBuilder(
              builder: (context, set) => RadioGroup<bool>(
                groupValue: conUnidades,
                onChanged: (v) => set(() => conUnidades = v ?? false),
                child: Column(
                  children: [
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: Text(tr('Eliminar solo el grupo')),
                      subtitle: Text(
                        tr('Sus {x} se conservan y pasan a «Sin grupo».', {
                          'x': cuenta(us.length, 'unidad', 'unidades'),
                        }),
                      ),
                    ),
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text(tr('Eliminar el grupo y sus unidades')),
                      subtitle: Text(
                        tr(
                          '{x} con '
                          '{x2}.',
                          {
                            'x': cuenta(us.length, 'unidad', 'unidades'),
                            'x2': cuenta(us.fold<int>(0, (s, u) => s + u.archivos), 'archivo', 'archivos'),
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
      if (ok == null || !context.mounted) return;
      final antes = e.resultados;
      await _hacer(context, () async {
        if (e.seleccion is NodoGrupo && (e.seleccion as NodoGrupo).id == id) {
          e.seleccionar(g.padre == null ? const NodoRaiz() : NodoGrupo(g.padre!));
        }
        await e.enTarea(
          tr('Eliminando «{nombre}»…', {'nombre': g.nombre}),
          () => c.agrupar(
            tr('Eliminar el grupo «{nombre}»', {'nombre': g.nombre}),
            () => c.eliminarGrupo(id, conUnidades: ok),
          ),
        );
        e.recargar(conservarCarpeta: true);
        e.refrescarResultados(antes);
      });
    case NodoUnidad(:final id):
      final u = e.unidad(id);
      if (u == null) return;
      final ok = await _confirmarEliminar<bool>(
        context,
        e,
        titulo: tr('Eliminar «{nombre}» del catálogo', {'nombre': u.nombre}),
        valor: () => true,
        contenido: [
          Text(
            tr(
              'Se quitan del catálogo la unidad y su contenido: '
              '{x} y {x2}'
              '{x3}.',
              {
                'x': cuenta(u.carpetas, 'carpeta', 'carpetas'),
                'x2': cuenta(u.archivos, 'archivo', 'archivos'),
                'x3': u.usado > 0 ? ' (${tamanoLegible(u.usado)})' : '',
              },
            ),
          ),
        ],
      );
      if (ok != true || !context.mounted) return;
      final antes = e.resultados;
      await _hacer(context, () async {
        if (e.ubicacion?.unidad == id) {
          while (e.ubicacion != null) {
            subirNivel(e);
          }
        }
        await e.enTarea(
          tr('Eliminando «{nombre}»…', {'nombre': u.nombre}),
          () => c.agrupar(tr('Eliminar «{nombre}»', {'nombre': u.nombre}), () => c.eliminarUnidad(id)),
        );
        e.recargar(conservarCarpeta: true);
        e.refrescarResultados(antes);
      });
    case NodoCarpeta(:final carpeta):
      await eliminarEntrada(context, e, carpeta);
    case NodoRaiz() when e.sesion.rapida:
      await cerrarRapida(context, e);
    case NodoRaiz():
      await eliminarArchivoCatalogo(context, e);
    case NodoSinGrupo():
      final us = e.unidadesSinGrupo();
      if (us.isEmpty) return;
      final ok = await _confirmarEliminar<bool>(
        context,
        e,
        titulo: tr('Eliminar todas las unidades de «Sin grupo»'),
        valor: () => true,
        boton: tr('Eliminar todas'),
        contenido: [
          Text(
            tr(
              'Se quitan del catálogo {x} con '
              '{x2}:',
              {
                'x': cuenta(us.length, 'unidad', 'unidades'),
                'x2': cuenta(us.fold<int>(0, (s, u) => s + u.archivos), 'archivo', 'archivos'),
              },
            ),
          ),
          const SizedBox(height: 8),
          for (final u in us.take(8)) Text('· ${u.nombre}', maxLines: 1, overflow: TextOverflow.ellipsis),
          if (us.length > 8) Text(tr('… y {n} más', {'n': miles(us.length - 8)})),
        ],
      );
      if (ok != true || !context.mounted) return;
      final antes = e.resultados;
      await _hacer(context, () async {
        e.seleccionar(const NodoRaiz());
        await e.enTarea(
          tr('Eliminando {x}…', {'x': cuenta(us.length, 'unidad', 'unidades')}),
          () => c.agrupar(tr('Eliminar {x} de «Sin grupo»', {'x': cuenta(us.length, 'unidad', 'unidades')}), () async {
            for (final u in us) {
              await c.eliminarUnidad(u.id);
            }
          }),
        );
        e.recargar(conservarCarpeta: true);
        e.refrescarResultados(antes);
      });
  }
}

/// Mueve todas las unidades de «Sin grupo» a un grupo.
Future<void> moverSinGrupo(BuildContext context, EstadoApp e) async {
  final c = e.catalogo;
  final us = e.unidadesSinGrupo();
  if (c == null || us.isEmpty) return;
  final r = await _elegirGrupo(
    context,
    e,
    titulo: tr('Mover las {x} de «Sin grupo» a…', {'x': cuenta(us.length, 'unidad', 'unidades')}),
    ninguno: tr('Sin grupo'),
    actual: null,
  );
  if (r == null || r.$1 == null || !context.mounted) return;
  await _hacer(context, () async {
    await c.agrupar(tr('Mover {x} de «Sin grupo»', {'x': cuenta(us.length, 'unidad', 'unidades')}), () {
      for (final u in us) {
        c.moverUnidad(u.id, r.$1);
      }
    });
    e.recargar(conservarCarpeta: true);
    e.desplegarHasta(e.rutaGrupo(r.$1!));
    e.seleccionar(NodoGrupo(r.$1!));
  });
}

/// Cambia el nombre del archivo del catálogo (en el disco, en la misma carpeta).
Future<void> renombrarArchivoCatalogo(BuildContext context, EstadoApp e, [String? nuevo]) async {
  final c = e.catalogo;
  if (c == null) return;
  final nombre = (nuevo ?? await _pedirNombre(context, tr('Cambiar el nombre del catálogo'), c.nombre))?.trim();
  if (nombre == null || nombre.isEmpty || nombre == c.nombre || !context.mounted) return;
  if (RegExp(r'[\\/:*?"<>|]').hasMatch(nombre)) {
    await mostrarError(context, 'El nombre no puede llevar estos caracteres: \\ / : * ? " < > |');
    return;
  }
  final antes = c.ruta;
  final destino = p.join(p.dirname(antes), '$nombre${p.extension(antes)}');
  if (File(destino).existsSync()) {
    await mostrarError(context, tr('Ya hay un archivo «{destino}» en esa carpeta.', {'destino': p.basename(destino)}));
    return;
  }
  await _hacer(context, () async {
    if (File(antes).existsSync()) await File(antes).rename(destino);
    c.ruta = destino;
    final a = e.ajustes;
    a.recientes = [for (final r in a.recientes) p.equals(r, antes) ? destino : r];
    a.abiertos = [for (final r in a.abiertos) p.equals(r, antes) ? destino : r];
    a.guardar();
    e.avisar();
  });
}

/// Envía el archivo del catálogo a la papelera, con doble confirmación. Es lo único del
/// programa que borra algo del disco (y se puede recuperar desde la papelera).
Future<void> eliminarArchivoCatalogo(BuildContext context, EstadoApp e) async {
  final c = e.catalogo;
  if (c == null || e.tarea != null) return;
  final ruta = c.ruta;
  final existe = File(ruta).existsSync();
  final cs = Theme.of(context).colorScheme;
  final uno = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      icon: Icono(Icons.delete_forever_outlined, color: cs.error),
      title: Text(tr('Eliminar el catálogo «{nombre}»', {'nombre': c.nombre})),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(lugarVisible(ruta)),
          const SizedBox(height: 12),
          Text(
            !existe
                ? tr('Este catálogo aún no se ha guardado: se cerrará sin guardar y se perderá.')
                : Platform.isAndroid
                ? tr(
                    'El catálogo se cerrará y se quitará de TotalTeca, con la copia que tiene en este aparato. '
                    'El archivo original ({lugar}) no se borra: si quieres borrarlo, hazlo desde su app '
                    '(Google Drive, Mis archivos…). Los discos y sus archivos no se tocan.',
                    {'lugar': carpetaVisible(ruta)},
                  )
                : tr(
                    'El archivo del catálogo se enviará a la papelera de Windows, con todos sus grupos y unidades. '
                    'Los discos y sus archivos no se tocan. Podrás recuperarlo desde la papelera.',
                  ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError),
          onPressed: () => Navigator.pop(d, true),
          child: Text(tr('Eliminar…')),
        ),
      ],
    ),
  );
  if (uno != true || !context.mounted) return;
  final dos = await confirmar(
    context,
    tr('¿Seguro?'),
    tr('Última confirmación: se eliminará «{ruta}». ¿Continuar?', {'ruta': p.basename(ruta)}),
    si: tr('Sí, eliminarlo'),
  );
  if (!dos || !context.mounted) return;
  e.cerrar(olvidar: true);
  if (!existe) return;
  await _hacer(context, () async {
    await enviarAPapelera(ruta);
    e.ajustes.quitarReciente(ruta);
    e.avisar();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              Platform.isAndroid
                  ? tr('«{ruta}» se ha quitado de TotalTeca.', {'ruta': p.basename(ruta)})
                  : tr('«{ruta}» está en la papelera.', {'ruta': p.basename(ruta)}),
            ),
          ),
        );
    }
  });
}

Future<void> eliminarEntrada(BuildContext context, EstadoApp e, Entrada x) async {
  final c = e.catalogo;
  if (c == null || e.tarea != null) return;
  final ok = await _confirmarEliminar<bool>(
    context,
    e,
    titulo: x.esCarpeta
        ? tr('Eliminar la carpeta «{nombre}»', {'nombre': x.nombre})
        : tr('Eliminar el archivo «{nombre}»', {'nombre': x.nombre}),
    valor: () => true,
    contenido: [
      SelectableText(c.rutaDe(x.id)),
      if (x.esCarpeta) ...[const SizedBox(height: 8), Text(tr('Se quita del catálogo con todo su contenido.'))],
    ],
  );
  if (ok != true || !context.mounted) return;
  final antes = e.resultados;
  await _hacer(context, () async {
    // Si se está viendo esa carpeta (o una de dentro), se sube a la que la contiene.
    final s = e.seleccion;
    if (x.esCarpeta && s is NodoCarpeta) {
      final dentro = s.carpeta.id == x.id || c.antepasados(s.carpeta.id).any((a) => a.id == x.id);
      if (dentro) {
        e.seleccionar(x.padre == null ? NodoUnidad(x.unidad) : NodoCarpeta(c.entrada(x.padre!)), marcar: null);
      }
    }
    await e.enTarea(
      tr('Eliminando «{nombre}»…', {'nombre': x.nombre}),
      () => c.agrupar(tr('Eliminar «{nombre}»', {'nombre': x.nombre}), () => c.eliminarEntrada(x.id)),
    );
    e.recargar(conservarCarpeta: true);
    e.refrescarResultados(antes);
  });
}

/// Comentario y nombres alternativos (para encontrarlo también por otro nombre) de un archivo o carpeta.
Future<void> editarNotasEntrada(BuildContext context, EstadoApp e, Entrada x) async {
  final c = e.catalogo;
  if (c == null) return;
  final comentario = TextEditingController(text: x.comentario);
  final alias = TextEditingController(text: x.nombresAlternativos.split('; ').where((n) => n.isNotEmpty).join('\n'));
  final ok = await mostrarDialogo<bool>(
    context: context,
    builder: (d) => AlertDialog(
      scrollable: true,
      title: Text(comillas(x.nombre)),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: comentario,
              autofocus: true,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('Comentario'), border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: alias,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: tr('Nombres alternativos (uno por línea)'),
                helperText: tr('La búsqueda también lo encuentra por estos nombres.'),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('Aceptar'))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    c.comentar(x.id, comentario.text.trim());
    c.ponerNombresAlternativos(x.id, alias.text.split('\n').map((n) => n.trim()).where((n) => n.isNotEmpty).toList());
    e.recargar();
  } catch (err) {
    if (context.mounted) await mostrarError(context, '$err');
  }
}

/// Botón derecho en el hueco del árbol (fuera de las filas): lo general de los catálogos.
/// Botón derecho en el hueco de la lista de la derecha: pegar en lo que se está viendo.
Future<void> menuHuecoLista(BuildContext context, EstadoApp e, Offset pos) async {
  final pp = portapapeles;
  final n = e.seleccion;
  await _mostrar(context, pos, [
    _opcion(
      Icons.content_paste,
      pp == null ? tr('Pegar') : tr('Pegar «{texto}»{x}', {'texto': pp.que.texto, 'x': pp.cortar ? ' (cortado)' : ''}),
      e.tarea == null && pp != null && n is! NodoCarpeta ? () => pegar(context, e, en: n) : null,
      atajo: 'Ctrl+V',
    ),
  ]);
}

Future<void> menuHuecoArbol(BuildContext context, EstadoApp e, Offset pos) async {
  final libre = e.tarea == null;
  VoidCallback? si(bool ok, VoidCallback f) => ok && libre ? f : null;
  final recientes = [
    for (final r in e.ajustes.recientes)
      if (e.sesionDe(r) == null) r,
  ];
  final sinGuardar = [
    for (final s in e.sesiones)
      if (s.catalogo?.cambiosSinGuardar ?? false) s,
  ];
  final pp = portapapeles;
  await _mostrar(context, pos, [
    // Pegar en el catálogo activo (lo copiado o cortado con Ctrl+C / Ctrl+X).
    if (pp != null && e.catalogo != null) ...[
      _opcion(
        Icons.content_paste,
        tr('Pegar «{texto}»{x} en «{nombre}»', {
          'texto': pp.que.texto,
          'x': pp.cortar ? tr(' (cortado)') : '',
          'nombre': e.catalogo!.nombre,
        }),
        si(true, () => pegar(context, e, en: const NodoRaiz())),
        atajo: 'Ctrl+V',
      ),
      const PopupMenuDivider(height: 7),
    ],
    _opcion(Icons.note_add_outlined, tr('Nuevo catálogo…'), si(true, () => nuevoCatalogo(context, e)), atajo: 'Ctrl+N'),
    _opcion(
      Icons.folder_open_outlined,
      tr('Abrir catálogo…'),
      si(true, () => abrirCatalogo(context, e)),
      atajo: 'Ctrl+O',
    ),
    if (recientes.isNotEmpty)
      _opcion(
        Icons.history,
        tr('Abrir reciente ▸'),
        si(true, () async {
          final r = await _mostrarRecientes(context, pos, recientes);
          if (r != null && context.mounted) await abrirCatalogo(context, e, r);
        }),
      ),
    _opcion(
      Icons.download_outlined,
      tr('Importar de CD Bank…'),
      si(true, () => importarCdBank(context, e)),
      atajo: 'Ctrl+I',
    ),
    _opcion(Icons.merge_type, tr('Unir catálogos…'), si(e.sesiones.length > 1, () => unirCatalogos(context, e))),
    const PopupMenuDivider(height: 7),
    _opcion(Icons.collections_bookmark_outlined, tr('Abrir colección…'), si(true, () => abrirColeccion(context, e))),
    if (e.ajustes.coleccionesRecientes.isNotEmpty)
      _opcion(
        Icons.history,
        tr('Colecciones recientes ▸'),
        si(true, () async {
          final r = await _mostrarRecientes(context, pos, e.ajustes.coleccionesRecientes);
          if (r != null && context.mounted) await abrirColeccion(context, e, r);
        }),
      ),
    _opcion(
      Icons.library_add_check_outlined,
      tr('Guardar los catálogos abiertos como colección…'),
      si(e.sesiones.isNotEmpty, () => guardarColeccion(context, e)),
    ),
    const PopupMenuDivider(height: 7),
    _opcion(
      Icons.save_outlined,
      sinGuardar.length > 1 ? tr('Guardar todos ({length})', {'length': sinGuardar.length}) : tr('Guardar todos'),
      si(sinGuardar.isNotEmpty, () async {
        final activo = e.sesion;
        for (final s in sinGuardar) {
          if (!context.mounted) return;
          e.activar(s);
          await guardarCatalogo(context, e);
        }
        if (e.sesiones.contains(activo)) e.activar(activo);
      }),
    ),
  ]);
}

/// Submenú «Abrir reciente ▸» (se abre en el mismo sitio, con barra si hay muchos).
Future<String?> _mostrarRecientes(BuildContext context, Offset pos, List<String> recientes) {
  final caja = Overlay.of(context).context.findRenderObject() as RenderBox;
  return menuUnico<String>(
    context: context,
    position: RelativeRect.fromRect(pos & const Size(1, 1), Offset.zero & caja.size),
    items: [
      for (final r in recientes)
        PopupMenuItem(
          value: r,
          height: 30,
          child: Tooltip(message: r, child: Text(p.basename(r))),
        ),
    ],
  );
}
